module ReducedLoot

public struct ReducedLootIndexedItem {
  public let item: ItemID;
  public let previous: Int32;
}

public struct ReducedLootBodyDecision {
  public let item: ItemID;
  public let profile: Int32;
  public let remove: Bool;
  public let applied: Bool;
}

public class ReducedLootSession extends ScriptableSystem {
  public let settings: ref<ReducedLootSettings>;
  public let epoch: Uint32;
  private let lock: RWLock;
  private let placements: ref<inkIntHashMap>;
  private let containers: ref<inkIntHashMap>;
  private let authoredSources: ref<inkIntHashMap>;
  private let districtContainers: ref<inkHashMap>;
  private let bodies: ref<inkIntHashMap>;
  private let decisions: array<ReducedLootBodyDecision>;
  private let personalHeads: ref<inkIntHashMap>;
  private let personal: array<ReducedLootIndexedItem>;
  private let profiles: array<Uint8>;

  public final static func Get(game: GameInstance) -> ref<ReducedLootSession> {
    return GameInstance.GetScriptableSystemsContainer(game).Get(n"ReducedLoot.ReducedLootSession") as ReducedLootSession;
  }

  public func OnAttach() -> Void {
    this.settings = new ReducedLootSettings();
    ModSettings.RegisterListenerToClass(this.settings);
    this.Reset(true);
  }

  public func OnRestored(saveVersion: Int32, gameVersion: Int32) -> Void {
    this.Reset(true);
  }

  public func OnDetach() -> Void {
    this.Reset(false);
    ModSettings.UnregisterListenerToClass(this.settings);
    this.settings = null;
  }

  private final func Reset(open: Bool) -> Void {
    RWLock.Acquire(this.lock);
    this.epoch += 1u;
    ArrayClear(this.decisions);
    ArrayClear(this.personal);
    ArrayClear(this.profiles);
    this.containers = null;
    this.placements = null;
    this.bodies = null;
    this.personalHeads = null;
    if open {
      if !IsDefined(this.authoredSources) { this.authoredSources = ReducedLootAuthoredSources(); };
      if !IsDefined(this.districtContainers) { this.districtContainers = ReducedLootDistrictContainer.BuildIndex(); };
      this.containers = new inkIntHashMap();
      this.placements = new inkIntHashMap();
      this.bodies = new inkIntHashMap();
      this.personalHeads = new inkIntHashMap();
    } else {
      this.authoredSources = null;
      this.districtContainers = null;
    };
    RWLock.Release(this.lock);
  }

  public final func Active() -> Bool {
    return IsDefined(this.settings) && this.settings.enabled && IsDefined(this.placements);
  }

  public final func IsAuthoredSource(source: Uint64) -> Bool {
    let authored: ref<inkIntHashMap> = this.authoredSources;
    return !IsDefined(authored) || authored.KeyExist(source);
  }

  public final func DistrictContainer(source: Uint64) -> wref<ReducedLootDistrictContainer> {
    let index: ref<inkHashMap> = this.districtContainers;
    if IsDefined(index) { return index.Get(source) as ReducedLootDistrictContainer; };
    return null;
  }

  private final func Intern(values: script_ref<array<Uint8>>) -> Int32 {
    let offset: Int32 = 0;
    let i: Int32;
    while offset < ArraySize(this.profiles) {
      i = 0;
      while i < 17 && this.profiles[offset + i] == Deref(values)[i] { i += 1; };
      if i == 17 { return offset / 17; };
      offset += 17;
    };
    for value in Deref(values) { ArrayPush(this.profiles, value); };
    return offset / 17;
  }

  public final static func Roll(chance: Uint8) -> Bool {
    return Cast<Int32>(chance) >= 100 || (Cast<Int32>(chance) > 0 && RandRange(0, 100) < Cast<Int32>(chance));
  }

  public final func PlacementNeedsValidation(source: Uint64, expected: Int32) -> Bool {
    let validate: Bool;
    RWLock.Acquire(this.lock);
    validate = this.Active() && source != 0ul && (!this.placements.KeyExist(source) || this.PlacementWasSuppressed(source, expected));
    RWLock.Release(this.lock);
    return validate;
  }

  private final func PlacementWasSuppressed(source: Uint64, category: Int32) -> Bool {
    return (this.placements.Get(source) & 31) == 2 * category + 1;
  }

  public final func SuppressPlacement(source: Uint64, epoch: Uint32, category: Int32) -> Bool {
    let values: array<Uint8>;
    let packed: Int32;
    let remove: Bool;
    RWLock.Acquire(this.lock);
    if this.Active() && this.epoch == epoch && source != 0ul && category >= 0 && category < 12 {
      if this.placements.KeyExist(source) {
        remove = this.PlacementWasSuppressed(source, category);
      } else {
        values = this.settings.Profile();
        remove = ReducedLootSession.Roll(values[category]);
        // The low five bits hold the category and decision so a changed slot cannot inherit another category's roll.
        packed = 32 * this.Intern(values) + 2 * category;
        this.placements.Insert(source, packed + (remove ? 1 : 0));
      };
    };
    RWLock.Release(this.lock);
    return remove;
  }

  public final func SeenContainer(source: Uint64) -> Bool {
    let seen: Bool;
    RWLock.Acquire(this.lock);
    seen = !this.Active() || this.containers.KeyExist(source);
    RWLock.Release(this.lock);
    return seen;
  }

  public final func ClaimContainer(source: Uint64, epoch: Uint32) -> Bool {
    let claim: Bool;
    RWLock.Acquire(this.lock);
    claim = this.Active() && this.epoch == epoch && source != 0ul && !this.containers.KeyExist(source);
    if claim { this.containers.Insert(source, 1); };
    RWLock.Release(this.lock);
    return claim;
  }

  // Both body adapters establish the first false-to-true loot generation. A failed removal consumes it too.
  public final func ClaimBody(source: Uint64, epoch: Uint32, stacks: script_ref<array<ReducedLootStack>>, out rolls: array<Bool>) -> Bool {
    let row: ReducedLootBodyDecision;
    let values: array<Uint8>;
    let claimed: Bool;
    RWLock.Acquire(this.lock);
    claimed = this.Active() && this.epoch == epoch && source != 0ul && ArraySize(Deref(stacks)) > 0 && !this.bodies.KeyExist(source);
    if claimed {
      values = this.settings.Profile();
      row.profile = this.Intern(values);
      this.bodies.Insert(source, ArraySize(this.decisions));
      for stack in Deref(stacks) {
        row.item = stack.id;
        row.remove = ReducedLootSession.Roll(values[stack.category]);
        ArrayPush(this.decisions, row);
        ArrayPush(rolls, row.remove);
      };
    };
    RWLock.Release(this.lock);
    return claimed;
  }

  public final func ConfirmBodyRemoval(source: Uint64, epoch: Uint32, item: ItemID, slot: Int32) -> Void {
    let index: Int32;
    RWLock.Acquire(this.lock);
    if this.epoch == epoch && IsDefined(this.bodies) && this.bodies.KeyExist(source) {
      index = this.bodies.Get(source) + slot;
      if ReducedLootSession.Exact(this.decisions[index].item, item) {
        this.decisions[index].applied = true;
      };
    };
    RWLock.Release(this.lock);
  }

  public final static func Exact(a: ItemID, b: ItemID) -> Bool {
    return Equals(a.id, b.id) && a.rngSeed == b.rngSeed && a.uniqueCounter == b.uniqueCounter && a.flags == b.flags;
  }

  public final func PersonalItem(id: ItemID, remember: Bool) -> Bool {
    let mark: ReducedLootIndexedItem;
    let bucket: Uint64 = TDBID.ToNumber(id.id) ^ Cast<Uint64>(id.rngSeed);
    let i: Int32 = -1;
    RWLock.Acquire(this.lock);
    if IsDefined(this.personalHeads) {
      if this.personalHeads.KeyExist(bucket) { i = this.personalHeads.Get(bucket); };
      mark.previous = i;
      while i >= 0 && !ReducedLootSession.Exact(this.personal[i].item, id) { i = this.personal[i].previous; };
      if remember && i < 0 {
        mark.item = id;
        i = ArraySize(this.personal);
        if mark.previous < 0 { this.personalHeads.Insert(bucket, i); } else { this.personalHeads.Set(bucket, i); };
        ArrayPush(this.personal, mark);
      };
    };
    RWLock.Release(this.lock);
    return i >= 0;
  }
}

@wrapMethod(DropAction)
public func CompleteAction(gameInstance: GameInstance) -> Void {
  let data: wref<gameItemData> = this.GetItemData();
  if IsDefined(this.GetExecutor() as PlayerPuppet) && IsDefined(data) && data.GetQuantity() > 0 && !data.HasTag(n"Quest") && !data.HasTag(n"UnequipBlocked") {
    ReducedLootRememberPersonalItem(gameInstance, data.GetID());
  };
  wrappedMethod(gameInstance);
}

public func ReducedLootRememberPersonalItem(game: GameInstance, id: ItemID) -> Void {
  let system: ref<ReducedLootSession>;
  let category: gamedataItemCategory = RPGManager.GetItemCategory(id);
  if Equals(category, gamedataItemCategory.Weapon) || Equals(category, gamedataItemCategory.Clothing) {
    system = ReducedLootSession.Get(game);
    if IsDefined(system) { system.PersonalItem(id, true); };
  };
}

@wrapMethod(RPGManager)
public final static func DropManyItems(gameInstance: GameInstance, obj: wref<GameObject>, const items: script_ref<[ItemModParams]>) -> Void {
  if IsDefined(obj as PlayerPuppet) {
    for entry in Deref(items) {
      if entry.quantity > 0 { ReducedLootRememberPersonalItem(gameInstance, entry.itemID); };
    };
  };
  wrappedMethod(gameInstance, obj, items);
}
