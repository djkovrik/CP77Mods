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
  let epoch: Uint32;
  if IsDefined(slot) {
    if slot.reducedLootChanceSuppressed {
      if slot.dropChance == 0.00 { slot.dropChance = slot.reducedLootOriginalChance; };
      slot.reducedLootChanceSuppressed = false;
    };
    system = ReducedLootSession.Get(this.GetGame());
    if IsDefined(system) && system.Active() && !this.m_markAsQuest {
      source = slot.GetEntityID();
      epoch = system.epoch;
      category = ReducedLootSlotCategory(slot, system, source);
      if category >= 0 && system.SuppressPlacement(source.hash, epoch, category) {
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
  return ReducedLootWeaponMode(this, this.GetTemplatePath());
}

func ReducedLootWeaponMode(container: ref<gameLootContainerBase>, path: ResRef) -> ReducedLootWeaponCaseMode {
  if NotEquals(container.containerType, gamedataContainerType.WeaponContainer) || NotEquals(container.GetClassName(), n"LootContainerObjectAnimatedByTransform") { return ReducedLootWeaponCaseMode.None; };
  if Equals(path, r"base\\gameplay\\loot\\containers\\weapon_cases\\weapon_case_small.ent")
    || Equals(path, r"base\\gameplay\\loot\\containers\\weapon_cases\\weapon_case_medium.ent")
    || Equals(path, r"base\\gameplay\\loot\\containers\\weapon_lockers\\weapon_locker_medium.ent") { return ReducedLootWeaponCaseMode.Mixed; };
  return ReducedLootWeaponCaseMode.None;
}

public func ReducedLootAuthoredSources() -> ref<inkIntHashMap> {
  let excluded: ref<inkIntHashMap> = new inkIntHashMap();
  // Known per-placement rewards, stashes and quest-managed inventories can have ordinary templates and empty loot tables.
  excluded.Insert(79824274540832240ul, 1);
  excluded.Insert(79827573075716873ul, 1);
  excluded.Insert(432986880493775462ul, 1);
  excluded.Insert(496485724090139540ul, 1);
  excluded.Insert(891432390189786428ul, 1);
  excluded.Insert(1409146951660023641ul, 1);
  excluded.Insert(1753549261761563805ul, 1);
  excluded.Insert(1985320582883308519ul, 1);
  excluded.Insert(2899805655737417898ul, 1);
  excluded.Insert(3739004167893506174ul, 1);
  excluded.Insert(3745881946856669338ul, 1);
  excluded.Insert(5082669358205523076ul, 1);
  excluded.Insert(5459119898865138052ul, 1);
  excluded.Insert(5720325528048656256ul, 1);
  excluded.Insert(6154106587216608690ul, 1);
  excluded.Insert(6241431501923450421ul, 1);
  excluded.Insert(6730901533430399351ul, 1);
  excluded.Insert(7059161813801334862ul, 1);
  excluded.Insert(7092563136604152146ul, 1);
  excluded.Insert(8037795550911068474ul, 1);
  excluded.Insert(8469097633634642470ul, 1);
  excluded.Insert(8701102783805217541ul, 1);
  excluded.Insert(8868037230970126847ul, 1);
  excluded.Insert(8922688652225114683ul, 1);
  excluded.Insert(9422911623922109177ul, 1);
  excluded.Insert(9505024007363278934ul, 1);
  excluded.Insert(9505026206386535356ul, 1);
  excluded.Insert(9505027305898163567ul, 1);
  excluded.Insert(9505029504921419989ul, 1);
  excluded.Insert(10086456136938350804ul, 1);
  excluded.Insert(10086459435473235437ul, 1);
  excluded.Insert(10511667361731175775ul, 1);
  excluded.Insert(10566518584108804899ul, 1);
  excluded.Insert(10702106913447062516ul, 1);
  excluded.Insert(10702110211981947149ul, 1);
  excluded.Insert(11327313176598041527ul, 1);
  excluded.Insert(11327314276109669738ul, 1);
  excluded.Insert(11543815617926237653ul, 1);
  excluded.Insert(11661313330470515802ul, 1);
  excluded.Insert(11870431742806750278ul, 1);
  excluded.Insert(13058022933896388346ul, 1);
  excluded.Insert(13593211904772435436ul, 1);
  excluded.Insert(14478812570954443175ul, 1);
  excluded.Insert(15270477053937935141ul, 1);
  excluded.Insert(15440477481746970548ul, 1);
  excluded.Insert(15490349157179505798ul, 1);
  excluded.Insert(16245496849618646017ul, 1);
  excluded.Insert(16797542096636133138ul, 1);
  excluded.Insert(17011028497188975896ul, 1);
  excluded.Insert(17011031795723860529ul, 1);
  excluded.Insert(17918584363930700053ul, 1);
  excluded.Insert(17930326915737824340ul, 1);
  excluded.Insert(17930328015249452551ul, 1);
  excluded.Insert(17930329114761080762ul, 1);
  excluded.Insert(18413943681902294967ul, 1);
  ReducedLootAddAuthoredPlacements(excluded);
  return excluded;
}

@addMethod(gameLootContainerBase)
public final func ReducedLootOrdinaryCase() -> Bool {
  let mode: ReducedLootWeaponCaseMode;
  return this.ReducedLootCheckContainer(mode);
}

@addMethod(gameLootContainerBase)
public final func ReducedLootCheckContainer(out mode: ReducedLootWeaponCaseMode, opt system: ref<ReducedLootSession>) -> Bool {
  let container: ref<gameContainerObjectBase> = this as gameContainerObjectBase;
  let ps: ref<gameLootContainerBasePS>;
  let district: wref<ReducedLootDistrictContainer>;
  let path: ResRef;
  let source: EntityID;
  mode = ReducedLootWeaponCaseMode.None;
  if !IsDefined(container) || this.IsShardContainer() || this.IsPlayerStash() || !this.IsLogicReady() || this.m_markAsQuest || !this.useAreaLoot { return false; };
  if !IsDefined(system) { system = ReducedLootSession.Get(this.GetGame()); };
  source = this.GetEntityID();
  if !IsDefined(system) || system.IsAuthoredSource(source.hash) { return false; };
  district = system.DistrictContainer(source.hash);
  if !IsDefined(district) && (TDBID.IsValid(this.contentAssignment) || ArraySize(this.lootTables) != 0) { return false; };
  ps = this.GetPS();
  if IsDefined(ps) && (ps.IsDisabled() || ps.IsMarkedAsQuest()) { return false; };
  path = this.GetTemplatePath();
  if IsDefined(district) && (!IsDefined(ps) || !district.Matches(path, this.contentAssignment, this.lootTables)) { return false; };
  if Equals(this.containerType, gamedataContainerType.WeaponContainer) {
    if !IsDefined(ps) { return false; };
    mode = ReducedLootWeaponMode(this, path);
    return NotEquals(mode, ReducedLootWeaponCaseMode.None);
  };
  // Story rewards and gear-return crates can have the same class, empty tables and an ordinary container type.
  switch this.containerType {
    case gamedataContainerType.AmmoCase:
      return Equals(path, r"base\\gameplay\\loot\\containers\\ammo_cases\\ammo_case_small.ent")
        || Equals(path, r"ep1\\gameplay\\loot\\containers\\ow_containers\\broken_octant_vb_drone.ent");
    case gamedataContainerType.ClothingContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\common_suitcases\\common_suitcase_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\equipment_cases\\equipment_case_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\equipment_cases\\equipment_case_medium.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\lockers\\locker_medium.ent");
    case gamedataContainerType.ConsumableContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\consumables_kits\\consumable_kit_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\first_aid_kits\\first_aid_kit_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\chemicals_chests\\chemicals_chest_medium.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\common_freezers\\common_freezer_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\ripperdoc_freezers\\medium_ripperdoc_freezer.ent");
    case gamedataContainerType.ComponentContainer:
      return Equals(path, r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\toolboxes\\medium_toolbox.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\ow_containers\\broken_drone.ent");
    case gamedataContainerType.Safe:
      return Equals(path, r"base\\gameplay\\loot\\containers\\safes\\safe_medium.ent");
    case gamedataContainerType.GadgetCase:
      return Equals(path, r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent");
    case gamedataContainerType.ValuableCrate:
      return Equals(path, r"base\\gameplay\\loot\\containers\\valuable_crates\\valuable_crate_small.ent");
    case gamedataContainerType.Misc:
      return Equals(path, r"base\\gameplay\\loot\\containers\\ow_containers\\laptop_bag.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\ow_containers\\bag.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\ow_containers\\backpack.ent")
        || Equals(path, r"base\\gameplay\\loot\\containers\\cupboards\\cupboard_small.ent");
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
  source = this.GetEntityID();
  system = ReducedLootSession.Get(this.GetGame());
  if !IsDefined(system) || system.SeenContainer(source.hash) { return result; };
  if !this.ReducedLootCheckContainer(mode, system) { return result; };
  epoch = system.epoch;
  if source.hash == 0ul || NotEquals(GameInstance.FindEntityByID(this.GetGame(), source), this) { return result; };
  if !GameInstance.GetTransactionSystem(this.GetGame()).GetItemList(this, items) { return result; };
  for item in items {
    if ReducedLootPolicy.Snapshot(item, candidate, mode) && !system.PersonalItem(candidate.id, false) {
      ArrayPush(stacks, candidate);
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
