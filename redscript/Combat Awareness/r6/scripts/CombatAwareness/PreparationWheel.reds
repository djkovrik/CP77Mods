module CombatAwareness

@addField(RadialWheelController)
public let caPanel: ref<PreparationPanel>;

@addField(RadialWheelController)
private let caPrepareHint: Bool;

@addField(PlayerPuppet)
public let caEditing: Bool;

@wrapMethod(RadialWheelController)
protected cb func OnInitialize() -> Bool {
  let result: Bool = wrappedMethod();
  this.GetPlayerControlledObject().RegisterInputListener(this, n"CA_Prepare");
  return result;
}

@wrapMethod(RadialWheelController)
protected cb func OnOpenWheelRequest(evt: ref<QuickSlotButtonHoldStartEvent>) -> Bool {
  let result: Bool = wrappedMethod(evt);

  if this.isActive {
    let system = AwarenessSystem.Get(this.playerPuppet.GetGame());
    system.wheel = this;
    this.CARefreshPrepare(system);
    let bb = this.GetBlackboardSystem().Get(GetAllBlackboardDefs().UI_PlayerBioMonitor);
    bb.SignalVariant(GetAllBlackboardDefs().UI_PlayerBioMonitor.BuffsList);
  };
  
  return result;
}

@addMethod(RadialWheelController)
public final func CARefreshPrepare(system: ref<AwarenessSystem>) -> Void {
  let enabled = system.tier > 0;
  if NotEquals(enabled, this.caPrepareHint) {
    let hint: InputHintData;
    this.CacheInputHintData(hint, n"CA_Prepare", n"CombatAwareness", 9, 9, AwarenessUI.Text("Prepare"));
    this.AddInputHint(hint, enabled);
    this.caPrepareHint = enabled;
  }
  if IsDefined(this.caPanel) {
    if enabled { 
      this.caPanel.Refresh(system); 
    } else { 
      this.Shutdown(); 
    };
  };
}

@wrapMethod(RadialWheelController)
protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
  let name: CName = ListenerAction.GetName(action);
  let pressed: Bool = ListenerAction.IsButtonJustPressed(action);

  if this.isActive && Equals(name, n"CA_Prepare") && pressed {
    let system = AwarenessSystem.Get(this.playerPuppet.GetGame());
    if system.tier == 0 { return wrappedMethod(action, consumer); }
    if IsDefined(this.caPanel) {
      let draft = this.caPanel.draft;
      if !system.CanConfirm(draft) { return true; }
      GameObject.PlaySoundEvent(this.playerPuppet, n"ui_menu_onpress");
      this.Shutdown();
      system.Confirm(draft);
    } else {
      this.playerPuppet.caEditing = true;
      let panel: ref<PreparationPanel> = new PreparationPanel();
      panel.Init(this);
      let angle: Float = this.ConvertVectorToAngle(this.quickSlotBlackboard.GetVector4(this.QuickSlotBlackboardDef.leftStick));
      if angle >= 0.0 { 
        panel.selected = PreparationPanel.Slot(angle); 
      };
      panel.draft = system.layout;
      panel.Refresh(system);
      this.caPanel = panel;
    };

    return true;
  };

  if IsDefined(this.caPanel) {
    if Equals(name, n"SelectWheelItem") && pressed {
      let mask = this.caPanel.draft ^ Training.Bit(this.caPanel.selected);
      let system = AwarenessSystem.Get(this.playerPuppet.GetGame());
      if (this.caPanel.draft & Training.Bit(this.caPanel.selected)) != 0 || system.CanConfirm(mask) {
        this.caPanel.draft = mask;
        GameObject.PlaySoundEvent(this.playerPuppet, n"ui_menu_onpress");
        this.caPanel.Refresh(system);
      };
    };

    if (Equals(name, n"CloseWheel") && ListenerAction.IsButtonJustReleased(action)) || (Equals(name, n"OpenPauseMenu") && pressed) {
      this.Shutdown();
    };

    return true;
  }

  return wrappedMethod(action, consumer);
}

// handle rotation
@wrapMethod(RadialWheelController)
protected cb func OnRadialAngleChanged(v: Vector4) -> Bool {
  if IsDefined(this.caPanel) {
    let degrees = this.ConvertVectorToAngle(v);

    if degrees >= 0.0 {
      let slot = PreparationPanel.Slot(degrees);
      if slot != this.caPanel.selected {
        this.caPanel.Focus(slot);
        this.PlaySound(n"Button", n"OnHover");
      };
    };

    return true;
  };

  return wrappedMethod(v);
}

@wrapMethod(RadialWheelController)
private final func Shutdown() -> Void {
  this.caPrepareHint = false;
  if IsDefined(this.playerPuppet) {
    let system = AwarenessSystem.Get(this.playerPuppet.GetGame());
    if system.wheel == this { 
      system.wheel = null; 
    };
  };

  if IsDefined(this.caPanel) {
    this.caPanel.Close(this.GetRootCompoundWidget());
    this.caPanel = null;
    this.playerPuppet.caEditing = false;
  };

  wrappedMethod();
}

@wrapMethod(QuickSlotsHoldDecisions)
public const func ToQuickSlotsBusy(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
  if (scriptInterface.executionOwner as PlayerPuppet).caEditing { 
    return false; 
  };

  return wrappedMethod(stateContext, scriptInterface);
}
