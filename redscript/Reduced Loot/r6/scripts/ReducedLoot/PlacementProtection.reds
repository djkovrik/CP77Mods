module ReducedLoot

private func ReducedLootProtectsPlacementModifier(modifier: wref<StatModifier_Record>) -> Bool {
  let stat: wref<Stat_Record>;
  let kind: gamedataStatType;
  if !IsDefined(modifier) { return true; };
  stat = modifier.StatType();
  if !IsDefined(stat) { return true; };
  kind = stat.StatType();
  return Equals(kind, gamedataStatType.IsItemIconic) || Equals(kind, gamedataStatType.Invalid) || Equals(kind, gamedataStatType.Count);
}

private func ReducedLootProtectsPlacementGroup(group: wref<StatModifierGroup_Record>, depth: Int32, visits: ref<inkIntHashMap>) -> Bool {
  let id: TweakDBID;
  let key: Uint64;
  let limitID: TweakDBID;
  let childCount: Int32;
  let count: Int32;
  let i: Int32;
  if !IsDefined(group) || depth >= 32 { return true; };
  id = group.GetID();
  if !TDBID.IsValid(id) { return true; };
  key = TDBID.ToNumber(id);
  // A group still on the current path forms a cycle. A completed group can be shared by several records.
  if IsDefined(visits) && visits.KeyExist(key) { return visits.Get(key) == 1; };
  childCount = group.GetRelatedModifierGroupsCount();
  if childCount > 0 && !IsDefined(visits) { visits = new inkIntHashMap(); };
  if IsDefined(visits) { visits.Insert(key, 1); };
  // An absent optional limit is ordinary. A nonempty link to a missing modifier must preserve the slot.
  TDBID.Append(id, t".statModsLimitModifier");
  limitID = TDB.GetForeignKey(id);
  if TDBID.IsValid(limitID) && ReducedLootProtectsPlacementModifier(TweakDBInterface.GetStatModifierRecord(limitID)) { return true; };
  count = group.GetStatModifiersCount();
  while i < count {
    if ReducedLootProtectsPlacementModifier(group.GetStatModifiersItem(i)) { return true; };
    i += 1;
  };
  i = 0;
  while i < childCount {
    if ReducedLootProtectsPlacementGroup(group.GetRelatedModifierGroupsItem(i), depth + 1, visits) { return true; };
    i += 1;
  };
  if IsDefined(visits) { visits.Set(key, 2); };
  return false;
}

private func ReducedLootProtectsPlacementQuality(quality: wref<Quality_Record>, visits: ref<inkIntHashMap>) -> Bool {
  let key: Uint64;
  let kind: gamedataQuality;
  let count: Int32;
  let i: Int32;
  if !IsDefined(quality) { return true; };
  if IsDefined(visits) {
    key = TDBID.ToNumber(quality.GetID());
    if key == 0ul { return true; };
    if visits.KeyExist(key) { return false; };
  };
  kind = quality.Type();
  if Equals(kind, gamedataQuality.Iconic) || Equals(kind, gamedataQuality.Invalid) || Equals(kind, gamedataQuality.Count) { return true; };
  count = quality.GetStatModifiersCount();
  while i < count {
    if ReducedLootProtectsPlacementModifier(quality.GetStatModifiersItem(i)) { return true; };
    i += 1;
  };
  if IsDefined(visits) { visits.Insert(key, 2); };
  return false;
}

public func ReducedLootProtectsPlacementRecord(record: wref<Item_Record>, opt visits: ref<inkIntHashMap>) -> Bool {
  let count: Int32;
  let i: Int32;
  if !IsDefined(record) || record.GetOnLootedCount() > 0 || ReducedLootProtectsPlacementQuality(record.Quality(), visits) { return true; };
  count = record.GetStatModifiersCount();
  while i < count {
    if ReducedLootProtectsPlacementModifier(record.GetStatModifiersItem(i)) { return true; };
    i += 1;
  };
  i = 0;
  count = record.GetStatModifierGroupsCount();
  if count > 1 && !IsDefined(visits) { visits = new inkIntHashMap(); };
  while i < count {
    if ReducedLootProtectsPlacementGroup(record.GetStatModifierGroupsItem(i), 0, visits) { return true; };
    i += 1;
  };
  return false;
}
