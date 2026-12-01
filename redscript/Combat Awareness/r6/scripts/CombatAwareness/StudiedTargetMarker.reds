module CombatAwareness

@addField(NPCPuppet)
private let caStudyMarker: NewMappinID;

class StudiedMarkerData extends MappinScriptData {}

@addField(QuestMappinController)
private let caStudyGlyph: ref<inkCanvas>;

@addMethod(QuestMappinController)
public final func CAIsStudyMarker() -> Bool {
  let pin = this.GetMappin();
  return IsDefined(pin) && IsDefined(pin.GetScriptData() as StudiedMarkerData);
}

@wrapMethod(BaseMappinBaseController)
public func GetWidgetForNameplateSlot() -> wref<inkWidget> {
  let quest: ref<QuestMappinController> = this as QuestMappinController;
  if IsDefined(quest) && quest.CAIsStudyMarker() { 
    return null; 
  };

  return wrappedMethod();
}

// keep study marker on its npc nameplate
@wrapMethod(QuestMappinController)
protected cb func OnNameplate(isNameplateVisible: Bool, nameplateController: wref<NpcNameplateGameController>) -> Bool {
  return wrappedMethod(isNameplateVisible && !this.CAIsStudyMarker(), nameplateController);
}

@wrapMethod(QuestMappinController)
protected cb func OnIntro() -> Bool {
  let result = wrappedMethod();
  let studied = this.CAIsStudyMarker();
  if !studied && (!IsDefined(this.caStudyGlyph) || !this.caStudyGlyph.IsVisible()) { 
    return result; 
  };

  let art = this.GetWidget(n"Canvas");
  let arrow = this.GetWidget(n"Arrow");
  if !IsDefined(art) || !IsDefined(arrow) { 
    return result; 
  };
  
  art.SetOpacity(studied ? 0.0 : 1.0);
  arrow.SetOpacity(studied ? 0.0 : 1.0);
  if !IsDefined(this.caStudyGlyph) {
    this.caStudyGlyph = new inkCanvas();
    this.caStudyGlyph.SetSize(20.0, 20.0);
    
    AwarenessUI.Center(this.caStudyGlyph, this.m_root, -5.0, -24.0);
    AwarenessUI.Corners(this.caStudyGlyph, 9.0, 4.5, n"MainColors.Black");
    
    let face: ref<inkCanvas> = new inkCanvas();
    face.SetSize(18.0, 18.0);
    AwarenessUI.Center(face, this.caStudyGlyph, 0.0, 0.0);
    AwarenessUI.Corners(face, 7.0, 2.5, n"MainColors.Blue");
    
    let outline: ref<inkCircle> = new inkCircle();
    outline.SetSize(7.0, 7.0);
    AwarenessUI.BindTint(outline, n"MainColors.Black");
    AwarenessUI.Center(outline, face, 0.0, 0.0);
    
    let dot: ref<inkCircle> = new inkCircle();
    dot.SetSize(4.5, 4.5);
    AwarenessUI.BindTint(dot, n"MainColors.Blue");
    AwarenessUI.Center(dot, face, 0.0, 0.0);
  };

  this.caStudyGlyph.SetVisible(studied);

  if studied {
    this.SetProjectToScreenSpace(true);
    this.OverrideScaleByDistance(true);
  };

  return result;
}

@addMethod(NPCPuppet)
public final func CAHideStudyMarker() -> Void {
  if this.caStudyMarker.value != 0ul {
    GameInstance.GetMappinSystem(this.GetGame()).UnregisterMappin(this.caStudyMarker);
    this.caStudyMarker.value = 0ul;
  };
}

@addMethod(NPCPuppet)
public final func CAShowStudyMarker() -> Void {
  if this.caStudyMarker.value != 0ul || !this.IsActive() { return; };
  let data: MappinData;
  data.mappinType = t"CombatAwareness.StudiedTargetMappin";
  data.variant = gamedataMappinVariant.AimVariant;
  data.active = true;
  data.scriptData = new StudiedMarkerData();
  data.visibleThroughWalls = false;
  this.caStudyMarker = GameInstance.GetMappinSystem(this.GetGame())
    .RegisterMappinWithObject(
      data, 
      this, 
      this.GetQuickHackIndicatorSlotName(), 
      Vector3(0.0, 0.0, 0.35)
    );
}

@wrapMethod(NPCPuppet)
protected cb func OnGameAttached() -> Bool {
  let result = wrappedMethod();
  let system = AwarenessSystem.Get(this.GetGame());
  if IsDefined(system) && system.tier > 0 && system.studied == this.GetEntityID() {
    this.CAShowStudyMarker();
  };
  return result;
}

@wrapMethod(NPCPuppet)
protected cb func OnDetach() -> Bool {
  this.CAHideStudyMarker();
  return wrappedMethod();
}

@wrapMethod(NPCPuppet)
protected func OnIncapacitated() -> Void {
  this.CAHideStudyMarker();
  wrappedMethod();
}

@wrapMethod(NPCPuppet)
protected cb func OnDeath(evt: ref<gameDeathEvent>) -> Bool {
  this.CAHideStudyMarker();
  return wrappedMethod(evt);
}
