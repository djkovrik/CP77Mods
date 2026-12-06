module ReducedLoot

public func ReducedLootAddAuthoredPlacements(excluded: ref<inkIntHashMap>) -> Void {
  // Stock tokens can belong to a quest or reward even with an empty assignment.
  excluded.Insert(6158925605269900739ul, 1);
  excluded.Insert(11749965723394349003ul, 1);
  excluded.Insert(13621719481657696916ul, 1);
  excluded.Insert(11404607959966468025ul, 1);
  excluded.Insert(17882877935844440844ul, 1);
  excluded.Insert(14023218029934727794ul, 1);
  excluded.Insert(9430201203822626375ul, 1);
  excluded.Insert(15383714640772131214ul, 1);
  excluded.Insert(10907632382600530067ul, 1);
  excluded.Insert(9761233030564656541ul, 1);
  excluded.Insert(17239089308040318338ul, 1);
  excluded.Insert(5725019128957721745ul, 1);
  excluded.Insert(7507659307053193576ul, 1);
  excluded.Insert(13894472881994026489ul, 1);
  excluded.Insert(10853856832942096019ul, 1);
  excluded.Insert(7234819275542835770ul, 1);
  excluded.Insert(16126313769453426758ul, 1);
  excluded.Insert(16882643612851987254ul, 1);
  excluded.Insert(1399305362257570210ul, 1);
  excluded.Insert(2512063370074978659ul, 1);
  excluded.Insert(8319504758004132322ul, 1);
  excluded.Insert(9556519189331838887ul, 1);
  excluded.Insert(12709106916316059147ul, 1);
  excluded.Insert(845699983162088061ul, 1);
  excluded.Insert(1789411702353421989ul, 1);
}

private func ReducedLootExpectedQueryCategory(path: ResRef, query: TweakDBID) -> Int32 {
  switch query {
    case t"Query.DrinkQuery":
    case t"Query.LowQualityDrink":
    case t"Query.MediumQualityDrink":
    case t"Query.GoodQualityDrink":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\drink_token.ent") ? 3 : -1;
    case t"Query.FoodQuery":
    case t"Query.GoodQualityFood":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\food_token.ent") ? 3 : -1;
    case t"Query.AlcoholQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\alcohol\\any_alcohol_token.ent") ? 3 : -1;
    case t"Query.LowQualityAlcohol":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\alcohol\\low_quality_alcohol.ent") ? 3 : -1;
    case t"Query.MediumQualityAlcohol":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\alcohol\\medium_quality_alcohol.ent") ? 3 : -1;
    case t"Query.SmallFoodQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\small_food_token.ent") ? 3 : -1;
    case t"Query.MediumFoodQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\medium_food_token.ent") ? 3 : -1;
    case t"Query.LargeFoodQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\large_food_token.ent") ? 3 : -1;
    case t"Query.GoodQualityAlcohol":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\alcohol\\good_quality_alcohol.ent") ? 3 : -1;
    case t"Query.TopQualityAlcohol":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\consumables\\alcohol\\top_quality_alcohol.ent") ? 3 : -1;
    case t"Query.SmallJunkTokenQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\misc\\small_junk_token.ent")
        || Equals(path, r"base\\gameplay\\loot\\tokens\\misc\\junk_token.ent") ? 1 : -1;
    case t"Query.LargeJunkTokenQuery":
    case t"Query.HighQualityJewellery":
    case t"Query.MaelstromJunk":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\misc\\large_junk_token.ent") ? 1 : -1;
    case t"Query.JunkTokenQuery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\misc\\junk_token.ent") ? 1 : -1;
    case t"Query.MediumJunkTokenQuery":
    case t"Query.Jewellery":
    case t"Query.MediumQualityJewellery":
      return Equals(path, r"base\\gameplay\\loot\\tokens\\misc\\medium_junk_token.ent") ? 1 : -1;
  };
  return -1;
}

public func ReducedLootSlotCategory(slot: ref<gameLootSlot>, system: ref<ReducedLootSession>, source: EntityID) -> Int32 {
  let path: ResRef;
  let className: CName;
  let fixed: ref<gameLootSlotSingleItem>;
  let query: ref<gameLootSlotSingleQuery>;
  let expected: Int32;
  if !IsDefined(slot) || !IsDefined(system) || slot.useAreaLoot || slot.IsQuest() || slot.IsDisabled() { return -1; };
  if slot.GetIsIconic() || Equals(slot.GetLootQuality(), gamedataQuality.Iconic) || Equals(slot.containerType, gamedataContainerType.QuestContainer) { return -1; };
  if source.hash == 0ul || system.IsAuthoredSource(source.hash) { return -1; };
  path = slot.GetTemplatePath();
  if !ResRef.IsValid(path) { return -1; };
  className = slot.GetClassName();
  if Equals(className, n"gameLootSlot") {
    return ReducedLootIsMoneyPlacement(slot, path) ? 0 : -1;
  };
  if ArraySize(slot.lootTables) != 0 || TDBID.IsValid(slot.contentAssignment) { return -1; };
  if Equals(className, n"gameLootSlotSingleQuery") {
    query = slot as gameLootSlotSingleQuery;
    expected = ReducedLootExpectedQueryCategory(path, query.queryTDBID);
    if expected < 0 { return -1; };
    if !system.PlacementNeedsValidation(source.hash, expected) { return -1; };
    return ReducedLootQueryCategory(query.queryTDBID, expected);
  };
  if (Equals(className, n"gameLootSlotSingleItem") && Equals(path, r"base\\gameplay\\loot\\tokens\\general_single_item_token.ent"))
    || (Equals(className, n"gameLootSlotSingleItemLongStreaming") && Equals(path, r"base\\gameplay\\loot\\tokens\\long_distance_single_item.ent")) {
    fixed = slot as gameLootSlotSingleItem;
    if TDBID.IsValid(fixed.itemTDBID) {
      return ReducedLootPolicy.WorldCategory(TweakDBInterface.GetItemRecord(fixed.itemTDBID));
    };
  };
  return -1;
}
