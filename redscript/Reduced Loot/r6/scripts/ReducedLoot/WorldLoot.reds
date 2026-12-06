module ReducedLoot

public enum ReducedLootWeaponCaseMode {
  None = 0,
  Mixed = 1,
  WeaponsOnly = 2
}

@addField(gameLootContainerBase)
private let reducedLootChanceSuppressed: Bool;

@addField(gameLootContainerBase)
private let reducedLootOriginalChance: Float;

@wrapMethod(gameLootContainerBase)
protected cb func OnGameAttached() -> Bool {
  let slot: ref<gameLootSlot> = this as gameLootSlot;
  let system: ref<ReducedLootSession>;
  let category: Int32;
  let source: EntityID;
  if IsDefined(slot) {
    if slot.reducedLootChanceSuppressed {
      if slot.dropChance == 0.00 { slot.dropChance = slot.reducedLootOriginalChance; };
      slot.reducedLootChanceSuppressed = false;
    };
    system = ReducedLootSession.Get(this.GetGame());
    if IsDefined(system) && system.Active() && !this.m_markAsQuest {
      source = slot.GetEntityID();
      category = ReducedLootPolicy.SlotCategory(slot);
      if category >= 0 && system.SuppressPlacement(source.hash, category) {
        slot.reducedLootOriginalChance = slot.dropChance;
        slot.reducedLootChanceSuppressed = true;
        slot.dropChance = 0.00;
      };
    };
  };
  return wrappedMethod();
}

@addMethod(gameLootContainerBase)
public final func ReducedLootWeaponCaseMode() -> ReducedLootWeaponCaseMode {
  let path: ResRef;
  if NotEquals(this.containerType, gamedataContainerType.WeaponContainer) || NotEquals(this.GetClassName(), n"LootContainerObjectAnimatedByTransform") { return ReducedLootWeaponCaseMode.None; };
  path = this.GetTemplatePath();
  if Equals(path, r"base\\gameplay\\loot\\containers\\weapon_cases\\weapon_case_small.ent") { return ReducedLootWeaponCaseMode.Mixed; };
  if Equals(path, r"base\\gameplay\\loot\\containers\\weapon_cases\\weapon_case_medium.ent") || Equals(path, r"base\\gameplay\\loot\\containers\\weapon_lockers\\weapon_locker_medium.ent") { return ReducedLootWeaponCaseMode.WeaponsOnly; };
  return ReducedLootWeaponCaseMode.None;
}

@addMethod(gameLootContainerBase)
private final func ReducedLootHasAuthoredCaseLoot() -> Bool {
  let source: EntityID = this.GetEntityID();
  // These placed cases belong to authored rewards, stashes or encounters even when their runtime loot tables are empty.
  switch source.hash {
    case 432986880493775462ul:
    case 891432390189786428ul:
    case 1753549261761563805ul:
    case 3745881946856669338ul:
    case 5720325528048656256ul:
    case 11661313330470515802ul:
    case 17918584363930700053ul:
    case 8469097633634642470ul:
    case 79824274540832240ul:
    case 17930326915737824340ul:
    case 17930328015249452551ul:
    case 13058022933896388346ul:
    case 17011028497188975896ul:
    case 17011031795723860529ul:
    case 10086456136938350804ul:
    case 10086459435473235437ul:
    case 16797542096636133138ul:
    case 10702110211981947149ul:
    case 10702106913447062516ul:
    case 11327314276109669738ul:
    case 11327313176598041527ul:
      return true;
  };
  return false;
}

@addMethod(gameLootContainerBase)
public final func ReducedLootClothingContainer() -> Bool {
  let ps: ref<gameLootContainerBasePS>;
  if !IsDefined(this as gameContainerObjectBase) || this.IsShardContainer() || !this.IsLogicReady() || this.m_markAsQuest || !this.useAreaLoot || TDBID.IsValid(this.contentAssignment) || ArraySize(this.lootTables) != 0 { return false; };
  switch this.containerType {
    case gamedataContainerType.Body:
    case gamedataContainerType.QuestContainer:
    case gamedataContainerType.ShardCaseContainer:
    case gamedataContainerType.Count:
    case gamedataContainerType.Invalid:
      return false;
  };
  ps = this.GetPS();
  if IsDefined(ps) && (ps.IsDisabled() || ps.IsMarkedAsQuest()) { return false; };
  if Equals(this.containerType, gamedataContainerType.WeaponContainer) && !IsDefined(ps) { return false; };
  return !this.ReducedLootHasAuthoredCaseLoot();
}

@addMethod(gameLootContainerBase)
public final func ReducedLootOrdinaryCase() -> Bool {
  let mode: ReducedLootWeaponCaseMode;
  return this.ReducedLootCheckContainer(mode);
}

@addMethod(gameLootContainerBase)
public final func ReducedLootCheckContainer(out mode: ReducedLootWeaponCaseMode) -> Bool {
  let ps: ref<gameLootContainerBasePS> = this.GetPS();
  let path: ResRef;
  mode = ReducedLootWeaponCaseMode.None;
  if NotEquals(this.GetClassName(), n"LootContainerObjectAnimatedByTransform") || !this.IsLogicReady() || this.m_markAsQuest || (IsDefined(ps) && (ps.IsDisabled() || ps.IsMarkedAsQuest())) || !this.useAreaLoot || TDBID.IsValid(this.contentAssignment) || ArraySize(this.lootTables) != 0 { return false; };
  if Equals(this.containerType, gamedataContainerType.WeaponContainer) {
    if !IsDefined(ps) || this.ReducedLootHasAuthoredCaseLoot() { return false; };
    mode = this.ReducedLootWeaponCaseMode();
    return NotEquals(mode, ReducedLootWeaponCaseMode.None);
  };
  path = this.GetTemplatePath();
  switch this.containerType {
    case gamedataContainerType.AmmoCase:
      return Equals(path, r"base\\gameplay\\loot\\containers\\ammo_cases\\ammo_case_small.ent");
    case gamedataContainerType.ClothingContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\common_suitcases\\common_suitcase_small.ent") || Equals(path, r"base\\gameplay\\loot\\containers\\equipment_cases\\equipment_case_small.ent");
    case gamedataContainerType.ConsumableContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\consumables_kits\\consumable_kit_small.ent") || Equals(path, r"base\\gameplay\\loot\\containers\\first_aid_kits\\first_aid_kit_small.ent");
    case gamedataContainerType.ComponentContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent") || Equals(path, r"base\\gameplay\\loot\\containers\\toolboxes\\medium_toolbox.ent");
    case gamedataContainerType.Safe:
      return Equals(path, r"base\\gameplay\\loot\\containers\\safes\\safe_medium.ent");
    case gamedataContainerType.GadgetCase:
      return Equals(path, r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent");
    case gamedataContainerType.Misc:
      return Equals(path, r"base\\gameplay\\loot\\containers\\ow_containers\\laptop_bag.ent");
  };
  return false;
}

@wrapMethod(gameLootContainerBase)
protected cb func OnInventoryFilledEvent(evt: ref<ContainerFilledEvent>) -> Bool {
  let result: Bool = wrappedMethod(evt);
  let system: ref<ReducedLootSession>;
  let source: EntityID;
  let epoch: Uint32;
  let items: array<wref<gameItemData>>;
  let stacks: array<ReducedLootStack>;
  let candidate: ReducedLootStack;
  let chances: array<Uint8>;
  let mode: ReducedLootWeaponCaseMode;
  let ordinary: Bool;
  let clothing: Bool;
  source = this.GetEntityID();
  system = ReducedLootSession.Get(this.GetGame());
  if !IsDefined(system) || system.SeenContainer(source.hash) { return result; };
  clothing = this.ReducedLootClothingContainer();
  ordinary = this.ReducedLootCheckContainer(mode);
  if !ordinary && !clothing { return result; };
  epoch = system.epoch;
  if source.hash == 0ul || NotEquals(GameInstance.FindEntityByID(this.GetGame(), source), this) { return result; };
  if !GameInstance.GetTransactionSystem(this.GetGame()).GetItemList(this, items) { return result; };
  for item in items {
    if ReducedLootPolicy.Snapshot(item, candidate, mode) {
      if candidate.category == 2 {
        if clothing && !system.PersonalItem(candidate.id, false) { ArrayPush(stacks, candidate); };
      } else {
        if ordinary && (candidate.category < 12 || !system.PersonalItem(candidate.id, false)) { ArrayPush(stacks, candidate); };
      };
    };
  };
  if ArraySize(stacks) > 0 && system.ClaimContainer(source.hash, epoch) {
    chances = system.settings.Profile();
    for stack in stacks {
      if ReducedLootSession.Roll(chances[stack.category]) {
        ReducedLootPolicy.Remove(system, epoch, this, source, stack);
      };
    };
  };
  return result;
}
