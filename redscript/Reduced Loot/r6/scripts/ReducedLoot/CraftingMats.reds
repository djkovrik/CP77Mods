module ReducedLoot

public class ReducedLootGeneration extends IScriptable {
  public let system: wref<ReducedLootSession>;
  public let epoch: Uint32;
  public let source: EntityID;
  private let beforeHeads: ref<inkIntHashMap>;
  private let before: array<ReducedLootIndexedItem>;
  public let captured: Bool;
  private let candidates: array<ReducedLootStack>;

  public final static func Begin(body: ref<NPCPuppet>) -> ref<ReducedLootGeneration> {
    let context: ref<ReducedLootGeneration>;
    let system: ref<ReducedLootSession>;
    if !IsDefined(body) || body.IsQuest() || body.IsCrowd() || body.WasLootGenerated() { return null; };
    system = ReducedLootSession.Get(body.GetGame());
    if !IsDefined(system) || !system.Active() { return null; };
    context = new ReducedLootGeneration();
    context.system = system;
    context.epoch = system.epoch;
    context.source = body.GetEntityID();
    return context;
  }

  public final func Before(body: ref<NPCPuppet>) -> Void {
    let items: array<wref<gameItemData>>;
    let entry: ReducedLootIndexedItem;
    let bucket: Uint64;
    this.captured = false;
    ArrayClear(this.candidates);
    if body.WasLootGenerated() || !GameInstance.GetTransactionSystem(body.GetGame()).GetItemList(body, items) { return; };
    ArrayClear(this.before);
    this.beforeHeads = null;
    if ArraySize(items) > 0 { this.beforeHeads = new inkIntHashMap(); };
    for item in items {
      if !IsDefined(item) || !ItemID.IsValid(item.GetID()) { return; };
      entry.item = item.GetID();
      bucket = ItemID.GetCombinedHash(entry.item);
      entry.previous = -1;
      if this.beforeHeads.KeyExist(bucket) {
        entry.previous = this.beforeHeads.Get(bucket);
        this.beforeHeads.Set(bucket, ArraySize(this.before));
      } else {
        this.beforeHeads.Insert(bucket, ArraySize(this.before));
      };
      ArrayPush(this.before, entry);
    };
    this.captured = true;
  }

  private final func WasPresent(id: ItemID) -> Bool {
    let bucket: Uint64;
    let index: Int32;
    if !IsDefined(this.beforeHeads) { return false; };
    bucket = ItemID.GetCombinedHash(id);
    if !this.beforeHeads.KeyExist(bucket) { return false; };
    index = this.beforeHeads.Get(bucket);
    while index >= 0 {
      if ReducedLootSession.Exact(this.before[index].item, id) { return true; };
      index = this.before[index].previous;
    };
    return false;
  }

  public final func After(body: ref<NPCPuppet>) -> Void {
    let ts: ref<TransactionSystem>;
    let items: array<wref<gameItemData>>;
    let stack: ReducedLootStack;
    if !this.captured { return; };
    this.captured = false;
    if !IsDefined(this.system) || !this.system.Active() || this.system.epoch != this.epoch || !body.WasLootGenerated() || body.IsQuest() || body.IsCrowd() { return; };
    ts = GameInstance.GetTransactionSystem(body.GetGame());
    if !ts.GetItemList(body, items) { return; };
    for item in items {
      if IsDefined(item) && !this.WasPresent(item.GetID()) && ReducedLootPolicy.Snapshot(item, stack)
        && !ts.HasItemInAnySlot(body, stack.id) && !this.system.PersonalItem(stack.id, false) {
        ArrayPush(this.candidates, stack);
      };
    };
  }

  public final func Apply(body: ref<NPCPuppet>) -> Void {
    let system: ref<ReducedLootSession> = this.system;
    let rolls: array<Bool>;
    let i: Int32;
    if !IsDefined(system) || !system.Active() || system.epoch != this.epoch || body.IsQuest() || body.IsCrowd() || !body.WasLootGenerated() || NotEquals(this.source, body.GetEntityID()) { return; };
    if ArraySize(this.candidates) == 0 || !system.ClaimBody(this.source.hash, this.epoch, this.candidates, rolls) { return; };
    while i < ArraySize(rolls) {
      if rolls[i] { ReducedLootPolicy.Remove(system, this.epoch, body, this.source, this.candidates[i], i); };
      i += 1;
    };
  }
}

@addField(NPCPuppet)
public let reducedLootWindow: ref<ReducedLootGeneration>;

@addField(DisposalDevice)
public let reducedLootDisposalActive: Bool;

@addField(DisposalDevice)
public let reducedLootTarget: wref<NPCPuppet>;

@addField(NPCPuppet)
public let reducedLootDisposal: ref<ReducedLootGeneration>;

@wrapMethod(NPCPuppet)
protected func OnIncapacitated() -> Void {
  let context: ref<ReducedLootGeneration>;
  if !this.IsIncapacitated() && !IsDefined(this.reducedLootWindow) {
    context = ReducedLootGeneration.Begin(this);
    this.reducedLootWindow = context;
  };
  wrappedMethod();
  if IsDefined(context) {
    this.reducedLootWindow = null;
    if this.IsIncapacitated() { context.Apply(this); };
  };
}

@wrapMethod(ScriptedPuppet)
protected func OnIncapacitated() -> Void {
  let body: ref<NPCPuppet> = this as NPCPuppet;
  wrappedMethod();
  if IsDefined(body) && IsDefined(body.reducedLootWindow) { body.reducedLootWindow.Before(body); };
}

@wrapMethod(AIActionHelper)
public final static func CombatQueriesInit(ownerPuppet: wref<ScriptedPuppet>) -> Void {
  let body: ref<NPCPuppet> = ownerPuppet as NPCPuppet;
  if IsDefined(body) && IsDefined(body.reducedLootWindow) { body.reducedLootWindow.After(body); };
  wrappedMethod(ownerPuppet);
}

@wrapMethod(DisposalDevice)
private final func TakedownAndDispose(isNonlethal: Bool) -> Void {
  let previous: Bool = this.reducedLootDisposalActive;
  let previousTarget: wref<NPCPuppet> = this.reducedLootTarget;
  this.reducedLootDisposalActive = true;
  this.reducedLootTarget = null;
  wrappedMethod(isNonlethal);
  if IsDefined(this.reducedLootTarget) { this.reducedLootTarget.reducedLootDisposal = null; };
  this.reducedLootTarget = previousTarget;
  this.reducedLootDisposalActive = previous;
}

@wrapMethod(DisposalDevice)
private final func SetNpcIsDisposedBlackboard() -> Void {
  let body: ref<NPCPuppet>;
  let context: ref<ReducedLootGeneration>;
  wrappedMethod();
  if this.reducedLootDisposalActive {
    this.reducedLootDisposalActive = false;
    body = this.m_npcBody as NPCPuppet;
    context = ReducedLootGeneration.Begin(body);
    if IsDefined(context) && !IsDefined(body.reducedLootDisposal) {
      context.Before(body);
      if context.captured {
        this.reducedLootTarget = body;
        body.reducedLootDisposal = context;
      };
    };
  };
}

@wrapMethod(RPGManager)
public final static func IsInventoryEmpty(object: wref<GameObject>) -> Bool {
  let body: ref<NPCPuppet> = object as NPCPuppet;
  let context: ref<ReducedLootGeneration>;
  if IsDefined(body) && IsDefined(body.reducedLootDisposal) {
    context = body.reducedLootDisposal;
    body.reducedLootDisposal = null;
    context.After(body);
    context.Apply(body);
  };
  return wrappedMethod(object);
}
