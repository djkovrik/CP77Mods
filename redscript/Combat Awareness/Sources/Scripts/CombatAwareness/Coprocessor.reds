module CombatAwareness

@addField(EquipmentSystemPlayerData)
private let caReplacingCortex: Bool;

@addMethod(EquipmentSystemPlayerData)
public final func CAInstalledTier() -> Int32 {
  let area = this.GetEquipArea(gamedataEquipmentArea.FrontalCortexCW);
  let count = ArraySize(area.equipSlots);

  if count == 0 { 
    return -1; 
  };

  let i: Int32 = 0;
  while i < count {
    switch ItemID.GetTDBID(area.equipSlots[i].itemID) {
      case t"Items.CATacticalCoprocessorUncommon":
      case t"Items.CATacticalCoprocessorUncommonPlus": return 2;
      case t"Items.CATacticalCoprocessorRare":
      case t"Items.CATacticalCoprocessorRarePlus": return 3;
      case t"Items.CATacticalCoprocessorEpic":
      case t"Items.CATacticalCoprocessorEpicPlus": return 4;
      case t"Items.CATacticalCoprocessorLegendary":
      case t"Items.CATacticalCoprocessorLegendaryPlus":
      case t"Items.CATacticalCoprocessorLegendaryPlusPlus": return 5;
    };
    i += 1;
  };

  return 0;
}

@wrapMethod(EquipmentSystemPlayerData)
private final const func UpdateUIBBAreaChanged(equipmentArea: gamedataEquipmentArea, slotIndex: Int32) -> Void {
  wrappedMethod(equipmentArea, slotIndex);

  if !this.m_equipPending && !this.caReplacingCortex && Equals(equipmentArea, gamedataEquipmentArea.FrontalCortexCW) {
    this.CAEquipmentChanged();
  };
}

@wrapMethod(EquipmentSystemPlayerData)
public final func OnReplaceEquipmentRequest(request: ref<ReplaceEquipmentRequest>) -> Void {
  this.caReplacingCortex = Equals(EquipmentSystem.GetEquipAreaType(request.itemID), gamedataEquipmentArea.FrontalCortexCW);
  wrappedMethod(request);

  if this.caReplacingCortex {
    this.caReplacingCortex = false;
    this.CAEquipmentChanged();
  };
}

@wrapMethod(EquipmentSystemPlayerData)
public final func OnRestored() -> Void {
  wrappedMethod();
  this.CAEquipmentChanged();
}

@wrapMethod(EquipmentSystemPlayerData)
public final func OnAttach() -> Void {
  wrappedMethod();
  this.CAEquipmentChanged();
}

@addMethod(EquipmentSystemPlayerData)
private final func CAEquipmentChanged() -> Void {
  let owner: ref<PlayerPuppet> = this.GetOwner() as PlayerPuppet;
  if IsDefined(owner) {
    let system: ref<AwarenessSystem> = AwarenessSystem.Get(owner.GetGame());
    if IsDefined(system) && system.player == owner {
      system.RefreshEquipment(this);
    };
  };
}
