module CarDealer.System

enum DealerClaimCall {
  External = 0,
  Refresh = 1,
  Registered = 2
}

class DealerOwnershipStamp extends IScriptable {}

@if(ModuleExists("ClaimVehicles"))
func ClassifyClaimBuyback(frames: array<StackTraceEntry>, id: TweakDBID) -> DealerClaimCall {
  let i: Int32 = 0;
  while i < ArraySize(frames) {
    let frame = frames[i];
    if Equals(frame.class, n"ClaimedVehicleTracking") && ClaimFrameMatches(frame.function, n"triggerVCDBuyback") {
      let tracker: ref<ClaimedVehicleTracking> = frame.object as ClaimedVehicleTracking;
      if IsDefined(tracker) && !tracker.matchVehicleUnlocked
        && (IsClaimRegistration(frames, i + 1, 1) || IsClaimRegistration(frames, i - 1, -1))
        && IsNewClaimInSavedGarage(tracker, id) {
        return DealerClaimCall.Registered;
      };
      return DealerClaimCall.Refresh;
    };
    i += 1;
  };
  return DealerClaimCall.External;
}

@if(ModuleExists("ClaimVehicles"))
func IsClaimRegistration(const frames: script_ref<array<StackTraceEntry>>, index: Int32, step: Int32) -> Bool {
  let parent: Int32 = index + step;
  if index < 0 || index >= ArraySize(Deref(frames)) || parent < 0 || parent >= ArraySize(Deref(frames)) {
    return false;
  };

  return Equals(Deref(frames)[index].class, n"ClaimedVehicleTracking") && ClaimFrameMatches(Deref(frames)[index].function, n"addClaimedVehicle")
    && Equals(Deref(frames)[parent].class, n"ClaimedVehicleTracking") && ClaimFrameMatches(Deref(frames)[parent].function, n"tryClaimVehicle");
}

@if(ModuleExists("ClaimVehicles"))
func IsNewClaimInSavedGarage(tracker: ref<ClaimedVehicleTracking>, id: TweakDBID) -> Bool {
  let expected: Int32 = tracker.useOriginalGarage ? 1 : 0;
  let count: Int32;
  for saved in tracker.originalGarage {
    if Equals(saved, id) {
      count += 1;
      if count > expected { return false; };
    };
  };
  return Equals(count, expected);
}

@if(ModuleExists("ClaimVehicles"))
func ClaimFrameMatches(functionName: CName, expected: CName) -> Bool {
  return Equals(functionName, expected) || StrBeginsWith(NameToString(functionName), NameToString(expected) + ";");
}

@if(ModuleExists("ClaimVehicles"))
func ExcludeClaimSales(player: ref<PlayerPuppet>, sold: ref<inkHashMap>) -> Void {
  if !IsDefined(player) { return; };
  let ps: ref<PlayerPuppetPS> = player.GetPS();
  if !IsDefined(ps) { return; };
  let tracker = ps.m_claimedVehicleTracking;
  if !IsDefined(tracker) { return; };
  if IsDefined(tracker.vehicleDB) {
    let history: array<ref<VehicleUnlockState>>;
    for entry in tracker.vehicleDB.vehiclesUnlockStateDB {
      if !IsDefined(entry) || !sold.KeyExist(TDBID.ToNumber(entry.vehicleRecordID)) {
        ArrayPush(history, entry);
      };
    };
    if ArraySize(history) != ArraySize(tracker.vehicleDB.vehiclesUnlockStateDB) {
      tracker.vehicleDB.vehiclesUnlockStateDB = history;
    };
  };
  let garage: array<TweakDBID>;
  for id in tracker.originalGarage {
    if !sold.KeyExist(TDBID.ToNumber(id)) {
      ArrayPush(garage, id);
    };
  };
  if ArraySize(garage) != ArraySize(tracker.originalGarage) {
    tracker.originalGarage = garage;
  };
  if sold.KeyExist(TDBID.ToNumber(tracker.lastVehicleRecordID)) {
    tracker.lastVehicleRecordID = t"";
  };
}
