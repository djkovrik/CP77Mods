module ReducedLoot

public class ReducedLootQueryRequest extends IScriptable {
  public let candidates: array<TweakDBID>;
  public let count: Int32;

  public func Read(query: TweakDBID) -> Void {
    // CET supplies the loaded query after this call. A missing reader leaves the request incomplete.
    this.count = 0;
  }
}

public func ReducedLootQueryCategory(query: TweakDBID, expected: Int32) -> Int32 {
  let request: ref<ReducedLootQueryRequest>;
  let checked: ref<inkIntHashMap>;
  if (expected != 1 && expected != 3) || !IsDefined(TweakDBInterface.GetItemQueryRecord(query)) { return -1; };
  request = new ReducedLootQueryRequest();
  request.Read(query);
  if request.count <= 0 || request.count != ArraySize(request.candidates) { return -1; };
  checked = new inkIntHashMap();
  for id in request.candidates {
    if !TDBID.IsValid(id) || ReducedLootPolicy.WorldCategory(TweakDBInterface.GetItemRecord(id), checked) != expected { return -1; };
  };
  return expected;
}
