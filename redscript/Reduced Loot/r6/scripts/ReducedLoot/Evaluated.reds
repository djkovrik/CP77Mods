module ReducedLoot

public struct ReducedLootStack {
  public let id: ItemID;
  public let quantity: Int32;
  public let category: Int32;
}

public abstract class ReducedLootPolicy {
  public final static func Category(record: wref<Item_Record>, opt weaponData: wref<gameItemData>, opt instanceRecipe: Bool) -> Int32 {
    let id: TweakDBID;
    let kind: gamedataItemType;
    let group: gamedataItemCategory;
    let itemType: wref<ItemType_Record>;
    let itemCategory: wref<ItemCategory_Record>;
    let consumable: ref<ConsumableItem_Record>;
    if !IsDefined(record) { return -1; };
    itemType = record.ItemType();
    itemCategory = record.ItemCategory();
    if !IsDefined(itemType) || !IsDefined(itemCategory) { return -1; };
    id = record.GetID();
    kind = itemType.Type();
    group = itemCategory.Type();
    if Equals(group, gamedataItemCategory.Count) || Equals(group, gamedataItemCategory.Invalid) || ReducedLootProtectsRecord(record, id, kind) { return -1; };
    if IsDefined(record as ItemRecipe_Record) || IsDefined(record as RecipeItem_Record) { return 11; };
    if instanceRecipe || record.TagsContains(n"Recipe") {
      if Equals(group, gamedataItemCategory.Weapon) && IsDefined(record as WeaponItem_Record) { return -1; };
      return 11;
    };
    if Equals(group, gamedataItemCategory.Clothing) { return 2; };
    if Equals(group, gamedataItemCategory.Weapon) {
      if !IsDefined(weaponData) || !IsDefined(record as WeaponItem_Record) || RPGManager.IsItemBroken(weaponData) || !weaponData.HasStatData(gamedataStatType.Quality) { return -1; };
      switch weaponData.GetStatValueByType(gamedataStatType.Quality) {
        case 0.00: return 12;
        case 1.00: return 13;
        case 2.00: return 14;
        case 3.00: return 15;
        case 4.00: return 16;
      };
      return -1;
    };
    if Equals(kind, gamedataItemType.Con_LongLasting) {
      consumable = record as ConsumableItem_Record;
      if IsDefined(consumable) && IsDefined(consumable.ConsumableBaseName()) {
        switch consumable.ConsumableBaseName().Type() {
          case gamedataConsumableBaseName.HealthBooster:
          case gamedataConsumableBaseName.StaminaBooster:
          case gamedataConsumableBaseName.MemoryBooster:
          case gamedataConsumableBaseName.CarryCapacityBooster:
          case gamedataConsumableBaseName.OxyBooster:
            return 5;
        };
      };
    };
    switch kind {
      case gamedataItemType.Gen_Misc:
        return Equals(id, t"Items.money") ? 0 : -1;
      case gamedataItemType.Gen_MoneyShard:
        return 0;
      case gamedataItemType.Gen_Junk:
      case gamedataItemType.Gen_Jewellery:
        return 1;
      case gamedataItemType.Con_Edible:
        return 3;
      case gamedataItemType.Con_Inhaler:
      case gamedataItemType.Con_Injector:
        return 4;
      case gamedataItemType.Gad_Grenade:
        return 6;
      case gamedataItemType.Con_Ammo:
        return 7;
      case gamedataItemType.Gen_CraftingMaterial:
        return 8;
      case gamedataItemType.Prt_Program:
        return 10;
    };
    return RPGManager.IsWeaponMod(kind) || RPGManager.IsScopeAttachment(kind) || RPGManager.IsMuzzleAttachment(kind) ? 9 : -1;
  }

  public final static func WorldCategory(record: wref<Item_Record>, opt checked: ref<inkIntHashMap>) -> Int32 {
    let category: Int32 = ReducedLootPolicy.Category(record);
    if category < 0 || ReducedLootProtectsPlacementRecord(record, checked) { return -1; };
    return category;
  }

  public final static func Snapshot(data: wref<gameItemData>, out stack: ReducedLootStack, opt mode: ReducedLootWeaponCaseMode) -> Bool {
    if !IsDefined(data) || !ItemID.IsValid(data.GetID()) || data.GetQuantity() <= 0 { return false; };
    if ReducedLootProtectsItem(data) { return false; };
    stack.id = data.GetID();
    stack.quantity = data.GetQuantity();
    stack.category = ReducedLootPolicy.Category(TweakDBInterface.GetItemRecord(stack.id.id), NotEquals(mode, ReducedLootWeaponCaseMode.None) ? data : null, data.HasTag(n"Recipe"));
    return stack.category >= 0 && (NotEquals(mode, ReducedLootWeaponCaseMode.WeaponsOnly) || stack.category == 2 || stack.category >= 12);
  }

  public final static func Remove(system: ref<ReducedLootSession>, epoch: Uint32, owner: ref<GameObject>, source: EntityID, stack: ReducedLootStack, opt bodySlot: Int32) -> Void {
    let ts: ref<TransactionSystem>;
    let current: ReducedLootStack;
    let data: wref<gameItemData>;
    let container: ref<gameLootContainerBase>;
    let body: ref<NPCPuppet>;
    let mode: ReducedLootWeaponCaseMode;
    if !IsDefined(owner) || !IsDefined(system) || !system.Active() || system.epoch != epoch || NotEquals(ReducedLootSession.Get(owner.GetGame()), system) { return; };
    if source.hash == 0ul || NotEquals(owner.GetEntityID(), source) || NotEquals(GameInstance.FindEntityByID(owner.GetGame(), source), owner) { return; };
    ts = GameInstance.GetTransactionSystem(owner.GetGame());
    data = ts.GetItemData(owner, stack.id);
    if !IsDefined(data) || !ReducedLootSession.Exact(data.GetID(), stack.id) || data.GetQuantity() != stack.quantity { return; };
    // The caller has consumed the source claim. Failure or an unexpected remainder must never trigger a retry.
    container = owner as gameLootContainerBase;
    body = owner as NPCPuppet;
    if IsDefined(container) {
      if !container.ReducedLootCheckContainer(mode, system) { return; };
    } else {
      if !IsDefined(body) || body.IsQuest() || body.IsCrowd() || !body.WasLootGenerated() || ts.HasItemInAnySlot(body, stack.id) { return; };
    };
    if !ReducedLootPolicy.Snapshot(data, current, mode) || current.category != stack.category || system.PersonalItem(stack.id, false) { return; };
    if !system.Active() || system.epoch != epoch { return; };
    if !ts.RemoveItem(owner, stack.id, stack.quantity) || ts.GetItemQuantity(owner, stack.id) != 0 {
      ModLog(n"ReducedLoot", "Whole-stack removal was refused or the remainder changed. Source claim retained.");
    } else {
      if IsDefined(body) { system.ConfirmBodyRemoval(source.hash, epoch, stack.id, bodySlot); };
    };
  }
}

public func ReducedLootProtectsItem(data: wref<gameItemData>) -> Bool {
  return data.HasTag(n"Quest")
    || data.HasTag(n"Iconic")
    || data.HasTag(n"IconicRecipe")
    || data.HasTag(n"DummyPart")
    || data.HasTag(n"UnequipBlocked")
    || data.HasTag(n"PermanentFood")
    || data.HasTag(n"Readable")
    || data.HasTag(n"Shard")
    || data.HasTag(n"Keycard")
    || RPGManager.IsItemIconic(data);
}
