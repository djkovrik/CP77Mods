module CombatAwareness

public class IntroTutorial extends ScriptableSystemRequest {
  public let system: wref<AwarenessSystem>;
  public let token: ref<inkGameNotificationToken>;

  protected cb func OnPageClosed(data: ref<inkGameNotificationData>) -> Bool {
    let confirmed = IsDefined(data) && data.token == this.token && IsDefined(this.token);
    this.token = null;
    if IsDefined(this.system) {
      this.system.FinishTutorialPage(this, confirmed);
    };
  }
}

@wrapMethod(PopupsManager)
protected cb func OnPlayerAttach(playerPuppet: ref<GameObject>) -> Bool {
  let result:  Bool = wrappedMethod(playerPuppet);
  let system: ref<AwarenessSystem> = AwarenessSystem.Get(playerPuppet.GetGame());
  if IsDefined(system) {
    system.tutorialUI = this;
    system.ScheduleTutorial();
  };
  return result;
}

@wrapMethod(PopupsManager)
protected cb func OnPlayerDetach(playerPuppet: ref<GameObject>) -> Bool {
  let system: ref<AwarenessSystem> = AwarenessSystem.Get(playerPuppet.GetGame());
  if IsDefined(system) && system.tutorialUI == this {
    system.tutorialUI = null;
    system.CancelTutorial();
  };
  return wrappedMethod(playerPuppet);
}

@wrapMethod(PopupsManager)
protected cb func OnMenuUpdate(isInMenu: Bool) -> Bool {
  let result = wrappedMethod(isInMenu);
  if !isInMenu {
    let player: ref<GameObject> = this.GetPlayerControlledObject();
    if IsDefined(player) {
      let system: ref<AwarenessSystem> = AwarenessSystem.Get(player.GetGame());
      if IsDefined(system) { system.ScheduleTutorial(); };
    };
  };
  return result;
}

@addMethod(PopupsManager)
public final func CACanShowTutorial(player: ref<PlayerPuppet>) -> Bool {
  if this.GetPlayerControlledObject() != player 
    || !this.CanShowExclusivePopUp()
    || this.m_activePopUp 
    || IsDefined(this.m_tutorialToken) 
    || this.m_tutorialOnHold
    || IsDefined(this.m_shardToken) 
    || IsDefined(this.m_codexToken) 
    || IsDefined(this.m_phoneMessageToken)
    || this.m_blackboard.GetBool(this.m_bbDefinition.Popup_IsShown)
    || this.GetSystemRequestsHandler().IsPreGame() 
    || this.GetSystemRequestsHandler().IsGamePaused()
    || player.IsInCombat() 
    || player.IsReplacer() {
      return false;
  };

  let psm = player.GetPlayerStateMachineBlackboard();
  return IsDefined(psm) 
    && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier) == EnumInt(GameplayTier.Tier1_FullGameplay);
}

@addMethod(PopupsManager)
public final func CAShowTutorial(request: ref<IntroTutorial>, page: Int32) -> Void {
  let data: ref<TutorialPopupData> = new TutorialPopupData();
  data.notificationName = n"djkovrik\\combatawareness\\ui\\tutorial.inkwidget";
  data.queueName = n"tutorial";
  data.requiredGameState = n"inkGameState";
  data.isBlocking = true;
  data.closeAtInput = true;
  data.pauseGame = true;
  data.isModal = true;
  data.position = PopupPosition.LowerLeft;
  data.videoType = VideoType.Unknown;

  if page == 0 {
    data.title = AwarenessUI.Text("TutorialPrepareTitle");
    data.message = AwarenessUI.Text("TutorialPrepareText");
    data.imageId = t"CombatAwareness.TutorialPrepare";
  } else {
    data.title = AwarenessUI.Text("TutorialStudyTitle");
    data.message = AwarenessUI.Text("TutorialStudyText");
    data.imageId = t"CombatAwareness.TutorialStudy";
  };

  request.token = this.ShowGameNotification(data);

  if IsDefined(request.token) {
    request.token.RegisterListener(request, n"OnPageClosed");
  };
}
