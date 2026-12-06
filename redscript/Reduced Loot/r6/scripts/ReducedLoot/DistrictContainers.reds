module ReducedLoot

public class ReducedLootDistrictContainer extends IScriptable {
  private let template: ResRef;
  private let tables: array<TweakDBID>;
  private let assignment: TweakDBID;

  public final func Matches(path: ResRef, assignment: TweakDBID, actual: script_ref<array<TweakDBID>>) -> Bool {
    if NotEquals(path, this.template) || NotEquals(assignment, this.assignment) || ArraySize(Deref(actual)) != ArraySize(this.tables) { return false; };
    for expected in this.tables {
      if !ArrayContains(Deref(actual), expected) { return false; };
    };
    return true;
  }

  private final static func Register(index: ref<inkHashMap>, owners: array<Uint64>, template: ResRef, tables: array<TweakDBID>, opt assignment: TweakDBID) -> Void {
    let district: ref<ReducedLootDistrictContainer> = new ReducedLootDistrictContainer();
    district.template = template;
    district.tables = tables;
    district.assignment = assignment;
    for owner in owners { index.Insert(owner, district); };
  }

  public final static func BuildIndex() -> ref<inkHashMap> {
    let index: ref<inkHashMap> = new inkHashMap();
    // District tables also occur on quest owners. Bind each audited placement to its complete table set.
    ReducedLootDistrictContainer.Register(index, [8683319736401763951ul],
      r"base\\gameplay\\loot\\containers\\chemicals_chests\\chemicals_chest_medium.ent", [t"Loot.CityCenterDowntownCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [9219584048977689099ul],
      r"base\\gameplay\\loot\\containers\\chemicals_chests\\chemicals_chest_medium.ent", [t"Loot.SantoDomingoRanchoConsumables"]);
    ReducedLootDistrictContainer.Register(index, [11060944903935828362ul],
      r"base\\gameplay\\loot\\containers\\common_suitcases\\common_suitcase_small.ent", [t"Loot.WatsonNIDJewellery"], t"DeviceContentAssignment.northside_industrial_district_generic");
    ReducedLootDistrictContainer.Register(index, [14891426673405421927ul],
      r"base\\gameplay\\loot\\containers\\common_suitcases\\common_suitcase_small.ent", [t"Loot.WestbrookJapanTownCraftingMaterials"], t"DeviceContentAssignment.japan_town_generic");
    ReducedLootDistrictContainer.Register(index, [11837818031281119747ul],
      r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent", [t"Loot.BadlandsGadgets"]);
    ReducedLootDistrictContainer.Register(index, [8251251814530150431ul],
      r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent", [t"Loot.CityCenterCorpoPlazaGadgets"]);
    ReducedLootDistrictContainer.Register(index, [11101756733259894949ul, 14444930707692374152ul],
      r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent", [t"Loot.CityCenterDowntownCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [9396163026270205119ul],
      r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent", [t"Loot.CityCenterDowntownGadgets"]);
    ReducedLootDistrictContainer.Register(index, [4587969075852959036ul],
      r"base\\gameplay\\loot\\containers\\crates\\crate_small.ent", [t"Loot.SantoDomingoArroyoGadgets"]);
    ReducedLootDistrictContainer.Register(index, [2051771540077032613ul],
      r"base\\gameplay\\loot\\containers\\equipment_cases\\equipment_case_medium.ent", [t"Loot.CityCenterDowntownCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [6859114229590121919ul],
      r"base\\gameplay\\loot\\containers\\equipment_cases\\equipment_case_medium.ent", [t"Loot.WatsonLittleChinaClothing"]);
    ReducedLootDistrictContainer.Register(index, [10886166837357940110ul],
      r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent", [t"Loot.PacificaCoastviewGadgets"]);
    ReducedLootDistrictContainer.Register(index, [17626941127101327234ul],
      r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent", [t"Loot.PacificaGadgets"]);
    ReducedLootDistrictContainer.Register(index, [5658084139862649812ul],
      r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent", [t"Loot.WatsonLittleChinaGadgets"], t"DeviceContentAssignment.little_china_generic");
    ReducedLootDistrictContainer.Register(index, [16287397722515356867ul],
      r"base\\gameplay\\loot\\containers\\gadgets_cases\\gadgets_case_small.ent", [t"Loot.WestbrookJapanTownGadgets"]);
    ReducedLootDistrictContainer.Register(index, [3977686491168070190ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\backpack.ent", [t"Loot.BadlandsInlandAvenueCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [13745384320619906676ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\backpack.ent", [t"Loot.HeywoodWellspringsCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [1608053147989284590ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\backpack.ent", [t"Loot.WestbrookJapanTownClothing"]);
    ReducedLootDistrictContainer.Register(index, [31875852351061931ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\broken_drone.ent", [t"Loot.HeywoodWellspringsCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [1368574246070173942ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\broken_drone.ent", [t"Loot.SantoDomingoRanchoCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [17525449322389611078ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\laptop_bag.ent", [t"Loot.HeywoodWellspringsConsumables"]);
    ReducedLootDistrictContainer.Register(index, [1163363272330593659ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\laptop_bag.ent", [t"Loot.WestbrookCharterHillConsumables"]);
    ReducedLootDistrictContainer.Register(index, [12068727854146889859ul],
      r"base\\gameplay\\loot\\containers\\ow_containers\\laptop_bag.ent", [t"Loot.WestbrookCharterHillCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [251978963509783483ul, 4583914872656067249ul, 7205113655751508796ul,
      7977944066899166878ul, 8683316437866879318ul, 8683318636890135740ul,
      8683320835913392162ul, 8683330731518046061ul, 11506850039020619704ul,
      17098165687341158890ul, 17343621818167461749ul, 17495267928165576735ul],
      r"base\\gameplay\\loot\\containers\\toolboxes\\medium_toolbox.ent", [t"Ammo.AmmoLootTable", t"Loot.CityCenterDowntownCraftingMaterials"]);
    ReducedLootDistrictContainer.Register(index, [14214942202060889810ul],
      r"base\\gameplay\\loot\\containers\\valuable_crates\\valuable_crate_small.ent", [t"Loot.CityCenterDowntownGadgets"]);
    ReducedLootDistrictContainer.Register(index, [7962282771948745866ul],
      r"base\\gameplay\\loot\\containers\\valuable_crates\\valuable_crate_small.ent", [t"Loot.PacificaCoastviewJunk"]);
    ReducedLootDistrictContainer.Register(index, [15382044691180357663ul],
      r"base\\gameplay\\loot\\containers\\valuable_crates\\valuable_crate_small.ent", [t"Loot.WatsonLittleChinaMisc"], t"DeviceContentAssignment.little_china_generic");
    ReducedLootDistrictContainer.Register(index, [9110855377032784885ul],
      r"base\\gameplay\\loot\\containers\\weapon_cases\\weapon_case_medium.ent", [t"Loot.WatsonLittleChinaWeaponMods", t"Loot.WatsonLittleChinaWeapons"], t"DeviceContentAssignment.little_china_generic");
    return index;
  }
}
