module ReducedLoot

public func ReducedLootProtectsRecord(record: wref<Item_Record>, id: TweakDBID, kind: gamedataItemType) -> Bool {
  if record.TagsContains(n"Quest")
    || record.TagsContains(n"Iconic")
    || record.TagsContains(n"UnequipBlocked")
    || record.TagsContains(n"PermanentFood")
    || record.TagsContains(n"Readable")
    || record.TagsContains(n"Shard")
    || record.TagsContains(n"Keycard")
    || record.TagsContains(n"IconicRecipe")
    || record.TagsContains(n"DummyPart")
    || record.StatModifiersContains(TweakDBInterface.GetStatModifierRecord(t"Quality.IconicItem")) { return true; };
  switch kind {
    case gamedataItemType.Count:
    case gamedataItemType.Invalid:
    case gamedataItemType.Gen_Keycard:
    case gamedataItemType.Gen_DataBank:
    case gamedataItemType.Gen_Readable:
    case gamedataItemType.Gen_Tarot:
    case gamedataItemType.Con_Skillbook:
    case gamedataItemType.CyberwareStatsShard:
    case gamedataItemType.CyberwareUpgradeShard:
      return true;
    case gamedataItemType.Con_Edible:
      // Both SQ026 breakfast items inherit ordinary food and drink records without the Quest tag.
      return Equals(id, t"Items.sq026_judy_coffee") || Equals(id, t"Items.sq026_judy_sandwich");
    case gamedataItemType.Con_Inhaler:
      return Equals(id, t"Items.TTReanimatorTutorial");
    case gamedataItemType.Clo_InnerChest:
    case gamedataItemType.Clo_Outfit:
    case gamedataItemType.Clo_OuterChest:
    case gamedataItemType.Clo_Head:
    case gamedataItemType.Clo_Legs:
      // These quest outfits from the original exclusions use ordinary clothing records.
      switch id {
        case t"Items.SQ012_Shirt_VoteForPeralez":
        case t"Items.SQ029_River_Romance_Shirt":
        case t"Items.SQ029_Police_Suit":
        case t"Items.SQ030_MaxTac_Chest":
        case t"Items.SQ030_MaxTac_Helmet":
        case t"Items.SQ030_MaxTac_Pants":
          return true;
      };
      return false;
    case gamedataItemType.Gad_Grenade:
      // Combat AI and the Detonate Grenade quickhack use inventory items of the same type as player grenades.
      switch id {
        case t"Items.NPCGrenadeFragRegular":
        case t"Items.NPCGrenadeEMPRegular":
        case t"Items.GrenadeFragRegular_VeryHard":
        case t"Items.GrenadeEMPRegular_VeryHard":
        case t"Items.GrenadeBiohazardRegular_VeryHard":
        case t"Items.GrenadeIncendiaryRegular_VeryHard":
        case t"Items.GrenadeFragRegularHack":
        case t"Items.GrenadeFlashRegularHack":
        case t"Items.GrenadeEMPRegularHack":
        case t"Items.GrenadeBiohazardRegularHack":
        case t"Items.GrenadeIncendiaryRegularHack":
        case t"Items.GrenadeReconRegularHack":
        case t"Items.GrenadeCuttingRegularHack":
        case t"Items.GrenadeSmokeOda":
        case t"Items.GrenadeSmokeOdaHarmless":
        case t"Items.GrenadeBiohazardYasha":
        case t"Items.Kurt_Knife_NPC":
        case t"Items.Kurt_Knife_NPC_KurtTakedown":
        case t"Items.Kurt_Knife_NPC_KurtTakedown_Dodgeable":
          return true;
      };
      return false;
  };
  return false;
}
