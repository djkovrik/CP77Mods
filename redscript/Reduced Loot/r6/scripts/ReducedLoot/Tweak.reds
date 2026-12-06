module ReducedLoot

public func ReducedLootProtectsRecord(record: wref<Item_Record>, opt allowWeapons: Bool) -> Bool {
  return record.TagsContains(n"Quest")
    || record.TagsContains(n"Iconic")
    || record.TagsContains(n"UnequipBlocked")
    || record.TagsContains(n"PermanentFood")
    || record.TagsContains(n"Readable")
    || record.TagsContains(n"Shard")
    || record.TagsContains(n"Keycard")
    || record.StatModifiersContains(TweakDBInterface.GetStatModifierRecord(t"Quality.IconicItem"))
    || (!allowWeapons && Equals(record.ItemCategory().Type(), gamedataItemCategory.Weapon));
}
