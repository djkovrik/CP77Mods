// CombatAwareness v0.9.0
module CombatAwareness

class ApplyLayout extends ScriptableSystemRequest {
  public let layout: Int32;
}
public class AwarenessSystem extends ScriptableSystem {
  public persistent let layout: Int32;
  public persistent let spent: Int32;
  public persistent let studied: EntityID;
  private persistent let tutorialPage: Int32;
  public let tutorialUI: wref<PopupsManager>;
  private let tutorial: ref<IntroTutorial>;
  private let tutorialTimer: DelayID;
  private persistent let group: CName;
  private persistent let anchor: Vector4;
  private persistent let anchorSource: EntityID;
  private persistent let hasPost: Bool;
  private persistent let reports: array<EntityID>;
  private persistent let detected: Bool;
  private persistent let reactionEnd: Float;
  private persistent let episode: Int32;
  public let player: wref<PlayerPuppet>;
  public let reportRevision: Int32;
  public let scannerHintRow: wref<inkCompoundWidget>;
  public let wheel: wref<RadialWheelController>;
  public let scanner: wref<scannerDetailsGameController>;
  public let tier: Int32;
  private let pending: ref<ApplyLayout>;
  private let layoutTimer: DelayID;
  private let reactionRequest: ref<CloseReaction>;
  private let reactionTimer: DelayID;
  private let enteringAway: Bool;
  private let lastContact: EntityID;
  private let lastContactAway: Bool;
  private let amplifiedShot: ref<PreparedShot>;
  private let deflectedShot: ref<PreparedShot>;
  private let equipmentKnown: Bool;
  private let layoutActive: Bool;
  public static func Get(gi: GameInstance) -> ref<AwarenessSystem> {
    return GameInstance.GetScriptableSystemsContainer(gi).Get(n"CombatAwareness.AwarenessSystem") as AwarenessSystem;
  }
  private func OnPlayerAttach(request: ref<PlayerAttachRequest>) -> Void {
    this.player = request.owner as PlayerPuppet;
    this.Restore();
  }
  private func OnPlayerDetach(request: ref<PlayerDetachRequest>) -> Void {
    if request.owner == this.player {
      this.CancelTutorial();
      this.Interrupt();
      this.CancelReactionTimer();
      this.tier = 0;
      this.equipmentKnown = false;
      this.layoutActive = false;
      this.player = null;
    };
  }
  public func OnRestored(saveVersion: Int32, gameVersion: Int32) -> Void {
    this.Restore();
  }
  private func StudiedNPC() -> ref<NPCPuppet> {
    if !EntityID.IsDefined(this.studied) { return null; };
    return GameInstance.FindEntityByID(this.GetGameInstance(), this.studied) as NPCPuppet;
  }
  public func ToggleStudy(target: ref<NPCPuppet>) -> Void {
    if this.tier == 0 || !IsDefined(target) { 
      return; 
    };
    if this.studied == target.GetEntityID() {
      target.CAHideStudyMarker();
      this.studied = EntityID();
      return;
    };
    let old: ref<NPCPuppet> = this.StudiedNPC();
    if IsDefined(old) { 
      old.CAHideStudyMarker(); 
    };
    this.Contact(target);
    this.studied = target.GetEntityID();
    target.CAShowStudyMarker();
  }
  private func Restore() -> Void {
    this.CancelTutorial();
    this.Interrupt();
    this.CancelReactionTimer();
    this.reportRevision += 1;
    let empty: EntityID;
    this.lastContact = empty;
    this.enteringAway = false;
    this.amplifiedShot = null;
    this.deflectedShot = null;
    if !IsDefined(this.player) { 
      return; 
    };
    this.equipmentKnown = false;
    this.RefreshEquipment(EquipmentSystem.GetInstance(this.player).GetPlayerData(this.player));
  }
  public func RefreshEquipment(data: ref<EquipmentSystemPlayerData>) -> Void {
    if !IsDefined(data) { 
      return; 
    }
    let tier: Int32 = data.CAInstalledTier();
    if tier < 0 || (this.equipmentKnown && tier == this.tier) {
       return; 
    }
    let restoring: Bool = !this.equipmentKnown;
    this.equipmentKnown = true;
    this.layoutActive = false;
    this.Interrupt();
    this.amplifiedShot = null;
    this.deflectedShot = null;
    let previousTier = this.tier;
    this.tier = tier;
    if tier > 0 {
      this.ScheduleTutorial();
    } else {
      this.CancelTutorial();
    };
    let profiles: array<Int32>;
    if restoring { 
      profiles = [2, 3, 5]; 
    }
    let slot = 2;
    while slot < 7 {
      let current = Training.Record(slot, tier);
      if restoring {
        let i = 0;
        while i < ArraySize(profiles) {
          let id = Training.Record(slot, profiles[i]);
          if id != current { 
            this.SetEffect(id, false); 
          };
          i += 1;
        }
      } else {
        let previous = Training.Record(slot, previousTier);
        if previous != current { this.SetEffect(previous, false); }
      };
      slot += 1;
    }
    let target = this.StudiedNPC();
    let studied = this.studied;
    if tier == 0 {
      if IsDefined(target) { target.CAHideStudyMarker(); }
      this.studied = EntityID();
    } else {
      if IsDefined(target) { target.CAShowStudyMarker(); }
    };
    if this.reactionEnd > 0.0 && !IsDefined(this.reactionRequest) {
      let remaining = this.reactionEnd - this.Now();
      if remaining > 0.0 {
        this.ScheduleReaction(MinF(remaining, Training.ReactionSeconds()));
      } else {
        this.reactionEnd = 0.0;
        this.Spend(1);
      };
    };
    this.Sync();
    if EntityID.IsDefined(studied) && !this.layoutActive {
      QuickhackModule.RequestRefreshQuickhackMenu(this.GetGameInstance(), studied);
    };
    if IsDefined(this.wheel) { 
      this.wheel.CARefreshPrepare(this); 
    };
    if IsDefined(this.scanner) { 
      this.scanner.CAObserve(); 
    };
  }
  public func ScheduleTutorial() -> Void {
    if this.tutorialPage >= 2 
      || this.tier <= 0 
      || !IsDefined(this.player)
      || !IsDefined(this.tutorialUI) 
      || IsDefined(this.tutorial) {
        return;
    };
    this.tutorial = new IntroTutorial();
    this.tutorial.system = this;
    this.tutorialTimer = GameInstance.GetDelaySystem(this.GetGameInstance()).DelayScriptableSystemRequest(this.GetClassName(), this.tutorial, 0.5, true);
  }
  public func CancelTutorial() -> Void {
    let request = this.tutorial;
    if !IsDefined(request) { 
      return;
    };
    this.tutorial = null;
    if IsDefined(request.token) {
      request.token.TriggerCallback(null);
      request.token = null;
    } else {
      GameInstance.GetDelaySystem(this.GetGameInstance()).CancelDelay(this.tutorialTimer);
    };
  }
  private func OnIntroTutorial(request: ref<IntroTutorial>) -> Void {
    if request != this.tutorial { 
      return; 
    };
    if this.tier <= 0 || !IsDefined(this.player) || !IsDefined(this.tutorialUI) {
      this.tutorial = null;
      return;
    };
    let gi = this.GetGameInstance();
    if this.tutorialUI.CACanShowTutorial(this.player) {
      this.tutorialUI.CAShowTutorial(request, this.tutorialPage);
    };
    if !IsDefined(request.token) && this.tutorial == request {
      this.tutorialTimer = GameInstance.GetDelaySystem(gi).DelayScriptableSystemRequest(this.GetClassName(), request, 2.0, true);
    };
  }
  public func FinishTutorialPage(request: ref<IntroTutorial>, confirmed: Bool) -> Void {
    if this.tutorial != request { return; };
    this.tutorial = null;
    if confirmed { 
      this.tutorialPage += 1; 
    };
    this.ScheduleTutorial();
  }
  public func CanConfirm(mask: Int32) -> Bool {
    return this.tier > 0 
      && mask >= 0 
      && mask <= 127 
      && Training.Total(mask) <= Training.Budget(this.tier);
  }
  private func Now() -> Float {
    return EngineTime.ToFloat(GameInstance.GetTimeSystem(this.GetGameInstance()).GetSimTime());
  }
  public func Confirm(mask: Int32) -> Void {
    if !this.CanConfirm(mask) {
      return; 
    }
    this.Interrupt();
    if mask == this.layout { 
      return; 
    }
    if this.player.IsInCombat() {
      let request: ref<ApplyLayout> = new ApplyLayout();
      request.layout = mask;
      this.pending = request;
      this.layoutTimer = GameInstance.GetDelaySystem(this.GetGameInstance()).DelayScriptableSystemRequest(this.GetClassName(), request, 2.0, true);
    } else {
      this.layout = mask;
      this.Sync();
    };
  }
  public func Interrupt() -> Void {
    if IsDefined(this.pending) {
      GameInstance.GetDelaySystem(this.GetGameInstance()).CancelDelay(this.layoutTimer);
      this.pending = null;
    }
  }
  private func OnApplyLayout(request: ref<ApplyLayout>) -> Void {
    if this.pending == request {
      this.pending = null;
      if !this.CanConfirm(request.layout) { return; }
      this.layout = request.layout;
      this.Sync();
    }
  }
  private func Available(slot: Int32) -> Bool {
    let bit: Int32 = Training.Bit(slot);
    return this.layoutActive && (this.layout & bit) != 0
      && (this.spent & bit) == 0 
      && IsDefined(this.player);
  }
  public func Ready(slot: Int32) -> Bool {
    if !this.Available(slot) { 
      return false ; 
    };
    if slot == 1 && this.reactionEnd > 0.0 { 
      return this.Now() < this.reactionEnd; 
    };
    return StatusEffectSystem.ObjectHasStatusEffect(this.player, Training.Record(slot, this.tier));
  }
  // sync with V real state
  public func Spend(slot: Int32) -> Void {
    let bit = Training.Bit(slot);
    if (this.spent & bit) == 0 {
      this.spent = this.spent | bit;
      this.SyncSlot(slot);
    };
  }
  private func SetEffect(id: TweakDBID, wanted: Bool) -> Bool {
    if Equals(wanted, StatusEffectSystem.ObjectHasStatusEffect(this.player, id)) { 
      return false; 
    }
    if wanted { 
      return StatusEffectHelper.ApplyStatusEffect(this.player, id); 
    }
    return StatusEffectHelper.RemoveStatusEffect(this.player, id);
  }
  private func SyncSlot(slot: Int32) -> Void {
    if !IsDefined(this.player) { 
      return; 
    }
    let id: TweakDBID = Training.Record(slot, this.tier);
    let wanted: Bool = this.Available(slot);
    if slot == 1 {
      let window = Training.ReactionWindow();
      if this.reactionEnd > 0.0 {
        this.SetEffect(id, false);
        let remaining = this.reactionEnd - this.Now();
        let showWindow = wanted && remaining > 0.0;
        this.SetEffect(window, showWindow);
        if showWindow {
          GameInstance.GetStatusEffectSystem(this.GetGameInstance()).SetStatusEffectRemainingDuration(this.player.GetEntityID(), window,remaining);
        };
        return;
      };
      this.SetEffect(window, false);
    };
    if this.SetEffect(id, wanted) && slot == 6 && EntityID.IsDefined(this.studied) {
      QuickhackModule.RequestRefreshQuickhackMenu(this.GetGameInstance(), this.studied);
    };
  }
  private func Sync() -> Void {
    this.layoutActive = this.CanConfirm(this.layout);
    let i = 0;
    while i < 7 { this.SyncSlot(i); i += 1; };
  }
  public func EnterCombat() -> Void {
    this.enteringAway = this.hasPost 
      && IsDefined(this.player) 
      && Vector4.Distance(this.player.GetWorldPosition(), this.anchor) > 18.0; // hardcoded for now
  }
  public func HasReport(source: EntityID) -> Bool {
    return ArrayContains(this.reports, source);
  }
  public func RecordReport(source: EntityID) -> Bool {
    if this.HasReport(source) { 
      return false; 
    }
    ArrayPush(this.reports, source);
    this.reportRevision += 1;
    return true;
  }
  public func Contact(source: ref<GameObject>) -> Void {
    if !IsDefined(source) || !IsDefined(this.player) { 
      return; 
    };
    let mayStart: Bool = this.enteringAway || !this.player.IsInCombat();
    this.enteringAway = false;
    let away: Bool = mayStart 
      && this.hasPost 
      && Vector4.DistanceSquared(this.player.GetWorldPosition(), this.anchor) > 324.0;
    if this.lastContact == source.GetEntityID() && Equals(this.lastContactAway, away) {
       return ; 
    };
    this.lastContact = source.GetEntityID();
    this.lastContactAway = away;
    let pos = source.GetWorldPosition();
    let squad: CName;
    if IsDefined(source as NPCPuppet) { 
      squad = AISquadHelper.GetSquadName(source); 
    };
    let sourceDistance = Vector4.Distance(pos, this.anchor);
    let knownSquads = IsNameValid(squad) && IsNameValid(this.group);
    if away 
      && source.GetEntityID() != this.anchorSource
      && (knownSquads ? NotEquals(squad, this.group) 
      && sourceDistance > 18.0 : sourceDistance > 90.0) {
        if this.player.IsBeingRevealed() || PreventionSystem.IsChasingPlayer(this.GetGameInstance()) {
          this.lastContactAway = false;
          return;
        }
        ArrayClear(this.reports);
        this.reportRevision += 1;
        this.spent = 0;
        this.detected = false;
        this.reactionEnd = 0.0;
        this.CancelReactionTimer();
        this.episode += 1;
        this.hasPost = false;
        this.amplifiedShot =null;
        this.deflectedShot = null;
        this.Sync();
    };
    if !this.hasPost {
      this.hasPost = true;
      this.anchor = pos;
      this.anchorSource = source.GetEntityID();
      this.group = squad;
    } else {
      if !IsNameValid(this.group) && IsNameValid(squad) { 
        this.group = squad; 
      };
    };
  }
  public func Detect(source: ref<GameObject>) -> Void {
    if !IsDefined(this.player) { 
      return; 
    }
    this.Contact(source);
    if this.detected { 
      return; 
    }
    this.detected = true;
    if this.Ready(1) {
      this.ScheduleReaction(Training.ReactionSeconds());
      this.SyncSlot(1);
    } else {
      this.Spend(1);
    };
  }
  private func ScheduleReaction(seconds: Float) -> Void {
    let request: ref<CloseReaction> = new CloseReaction();
    request.episode = this.episode;
    this.reactionRequest = request;
    this.reactionEnd = this.Now() + seconds;
    this.reactionTimer = GameInstance.GetDelaySystem(this.GetGameInstance()).DelayScriptableSystemRequest(this.GetClassName(), request, seconds, true);
  }
  private func CancelReactionTimer() -> Void {
    if IsDefined(this.reactionRequest) {
      GameInstance.GetDelaySystem(this.GetGameInstance()).CancelDelay(this.reactionTimer);
      this.reactionRequest = null;
    };
  }
  private func OnCloseReaction(request: ref<CloseReaction>) -> Void {
    if this.reactionRequest == request && request.episode == this.episode {
      this.reactionRequest = null;
      this.reactionEnd = 0.0;
      this.Spend(1);
    };
  }
  public func Maneuver() -> Bool {
    if this.reactionEnd <= 0.0 || !this.Ready(1) { return false; };
    this.reactionEnd = 0.0;
    this.CancelReactionTimer();
    this.Spend(1);
    return true;
  }
  public func Amplify(hit: ref<gameHitEvent>) -> Bool {
    if IsDefined(this.amplifiedShot) { 
      return this.amplifiedShot.Matches(hit); 
    };
    if hit.target.GetEntityID() != this.studied || !this.Ready(3) { 
      return false; 
    };
    this.amplifiedShot = PreparedShot.FromHit(hit);
    this.Spend(3);
    return true;
  }
  public func Deflect(hit: ref<gameHitEvent>) -> Bool {
    if IsDefined(this.deflectedShot) { 
      return this.deflectedShot.Matches(hit); 
    }
    if (this.spent & Training.Bit(4)) != 0 { 
      return false;
    }
    let ready = this.Ready(4);
    this.Spend(4);
    if ready {
      this.deflectedShot = PreparedShot.FromHit(hit);
    };
    return ready;
  }
}
public abstract class AwarenessUI {
  // lockeys helper
  public static func Text(key: String) -> String {
    return GetLocalizedTextByKey(StringToName("Mod-CombatAwareness-" + key));
  }
  // coloring helper
  public static func BindTint(widget: ref<inkWidget>, color: CName) -> Void {
    widget.SetStyle(r"base\\gameplay\\gui\\common\\main_colors.inkstyle");
    widget.BindProperty(n"tintColor", color);
  }
  public static func Center(widget: ref<inkWidget>, parent: ref<inkCompoundWidget>, x: Float, y: Float) -> Void {
    widget.SetAnchor(inkEAnchor.Centered);
    widget.SetAnchorPoint(0.5, 0.5);
    widget.SetTranslation(x, y);
    widget.Reparent(parent);
  }
  // centering helper
  public static func Label(parent: ref<inkCompoundWidget>, x: Float, y: Float, size: Int32, opt color: CName) -> ref<inkText> {
    let label: ref<inkText> = new inkText();
    label.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily", n"Medium");
    label.SetFontSize(size);
    label.SetFitToContent(true);
    label.SetHorizontalAlignment(textHorizontalAlignment.Center);
    AwarenessUI.BindTint(label, IsNameValid(color) ? color : n"MainColors.White");
    AwarenessUI.Center(label, parent, x, y);
    return label;
  }
  // corners helpers
  public static func Corners(parent: ref<inkCompoundWidget>, length: Float, thickness: Float, color: CName) -> Void {
    AwarenessUI.CornerStroke(parent, false, length, thickness, color);
    AwarenessUI.CornerStroke(parent, false, thickness, length, color);
    AwarenessUI.CornerStroke(parent, true, length, thickness, color);
    AwarenessUI.CornerStroke(parent, true, thickness, length, color);
  }
  private static func CornerStroke(parent: ref<inkCompoundWidget>, bottom: Bool, width: Float, height: Float, color: CName) -> Void {
    let stroke: ref<inkRectangle> = new inkRectangle();
    stroke.SetSize(width, height);
    if IsDefined(parent as inkFlex) {
      stroke.SetHAlign(bottom ? inkEHorizontalAlign.Right : inkEHorizontalAlign.Left);
      stroke.SetVAlign(bottom ? inkEVerticalAlign.Bottom : inkEVerticalAlign.Top);
    } else {
      stroke.SetAnchor(bottom ? inkEAnchor.BottomRight : inkEAnchor.TopLeft);
      let edge = bottom ? 1.0 : 0.0;
      stroke.SetAnchorPoint(edge, edge);
    };
    AwarenessUI.BindTint(stroke, color);
    stroke.Reparent(parent);
  }
}
@addField(SingleCooldownManager)
public let caReadinessRow: Bool;
@addField(inkCooldownGameController)
private let caRows: array<wref<SingleCooldownManager>>;
@addField(inkCooldownGameController)
private let caSeen: Int32;
@addField(inkCooldownGameController)
private let caVisible: Int32;
@wrapMethod(buffListItemLogicController)
private final func SetTimeText(f: Float) -> Void {
  if f > 0.0 && IsDefined(this.m_statusEffectRecord) && this.m_statusEffectRecord.GetID() == Training.ReactionWindow() {
    wrappedMethod(Cast<Float>(CeilF(f)));
  } else {
    wrappedMethod(f);
  };
}
@wrapMethod(inkCooldownGameController)
public final func RequestCooldownVisualization(buffData: UIBuffInfo) -> Void {
  let slot = Training.Slot(buffData.buffID);
  if slot < 0 || this.m_maxCooldowns <= 0 || NotEquals(this.m_mode, ECooldownGameControllerMode.BUFFS_AND_DEBUFFS) {
    wrappedMethod(buffData);
    return;
  };
  let bit = Training.Bit(slot);
  this.caSeen = this.caSeen | bit;
  if (this.caVisible & bit) != 0 {
    let current = this.caRows[slot];
    if !current.IsIDMatch(buffData.buffID) {
      current.RemoveCooldown();
      current.ActivateCooldown(buffData);
    } else {
      if buffData.buffID == Training.ReactionWindow(){ 
        current.CAUpdateReactionTime(buffData.timeRemaining); 
      }
    };
    return;
  };
  if ArraySize(this.caRows) == 0 { 
    ArrayResize(this.caRows, 7); 
  };
  let row = this.caRows[slot];
  if !IsDefined(row) {
    let widget = this.SpawnFromLocal(inkWidgetRef.Get(this.m_poolHolder), n"SingleCooldownBar");
    if !IsDefined(widget) { 
      return; 
    }
    row = widget.GetController() as SingleCooldownManager;
    if !IsDefined(row) { 
      return; 
    }
    widget.SetVAlign(inkEVerticalAlign.Top);
    widget.SetHAlign(inkEHorizontalAlign.Left);
    row.Init(this.m_poolHolder, this.m_cooldownContainer);
    row.caReadinessRow = true;
    this.caRows[slot] = row;
  };
  row.ActivateCooldown(buffData);
  this.caVisible = this.caVisible | bit;
}
@wrapMethod(inkCooldownGameController)
protected cb func OnEffectUpdate(v: Variant) -> Bool {
  this.caSeen = 0;
  let result = wrappedMethod(v);
  if this.caVisible != this.caSeen {
    let i = 0;
    while i < ArraySize(this.caRows) {
      let bit = Training.Bit(i);
      if (this.caVisible & bit) != 0 && (this.caSeen & bit) == 0 {
        this.caRows[i].RemoveCooldown();
        this.caVisible = this.caVisible ^ bit;
      };
      i += 1;
    };
  };
  return result;
}
@wrapMethod(SingleCooldownManager)
private final func FillOutroAnimationStart() -> Void {
  if this.caReadinessRow {
    this.FillIntroAnimationStart();
    return;
  };
  wrappedMethod();
}
@wrapMethod(SingleCooldownManager)
private final func SetTimeRemaining(time: Float) -> Void {
  if this.caReadinessRow {
    if this.IsIDMatch(Training.ReactionWindow()) { this.CAUpdateReactionTime(time); }
    else { inkTextRef.SetText(this.m_timeRemaining, ""); };
    return;
  };
  wrappedMethod(time);
}
@addMethod(SingleCooldownManager)
public final func CAUpdateReactionTime(time: Float) -> Void {
  inkTextRef.SetText(this.m_timeRemaining, IntToString(CeilF(MaxF(time, 0.0))));
}
class CloseReaction extends ScriptableSystemRequest {
  public let episode: Int32;
}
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
@wrapMethod(PlayerPuppet)
protected cb func OnCombatStateChanged(newState: Int32) -> Bool {
  if newState == 1 && !this.m_inCombat { 
    AwarenessSystem.Get(this.GetGame()).EnterCombat(); 
  };
  return wrappedMethod(newState);
}
@wrapMethod(NPCPuppet)
protected cb func OnPlayerDetectionChangedEvent(evt: ref<PlayerDetectionChangedEvent>) -> Bool {
  let previous: Float = this.GetDetectionPercentage();
  let result: Bool = wrappedMethod(evt);
  let detected = evt.newDetectionValue >= 100.0 && previous < 100.0;
  if (detected || (evt.newDetectionValue > 0.0 && previous <= 0.0)) && Training.CanStudy(this, GetPlayer(this.GetGame())) {
    let system = AwarenessSystem.Get(this.GetGame());
    if detected { 
      system.Detect(this); 
    } else { 
      system.Contact(this); 
    };
  };
  return result;
}
@wrapMethod(SensorDevice)
protected cb func OnOnDetectedEvent(evt: ref<OnDetectedEvent>) -> Bool {
  if IsDefined(this as SurveillanceCamera) 
    && evt.isVisible && evt.target.IsPlayer() 
    && !this.m_playerDetected
    && this.CACanDetectPlayer(evt.target) {
      let system = AwarenessSystem.Get(this.GetGame());
      system.Detect(this);
      if system.Ready(0) && !this.m_isPLAYERSAFETargetLock {
        ReconSignal.Show(system, this, "Detecting");
      };
  };
  return wrappedMethod(evt);
}
@addField(ReloadEvents)
private let caFastReload: Bool;
@addField(ReloadEvents)
private let caReloadStat: gamedataStatType;
@addField(ReloadEvents)
private let caReloadFraction: Float;
@wrapMethod(NoAmmoDecisions)
protected final const func ToReload(const stateContext: ref<StateContext>, const scriptInterface: ref<StateGameScriptInterface>) -> Bool {
  let wrapped: Bool = wrappedMethod(stateContext, scriptInterface);
  if wrapped && scriptInterface.IsActionJustPressed(n"RangedAttack") {
    let last = stateContext.GetPermanentIntParameter(this.GetLastChargePressCount());
    if !last.valid || last.value != Cast<Int32>(scriptInterface.GetActionPressCount(n"RangedAttack")) {
      stateContext.SetTemporaryBoolParameter(this.IsRightWeaponLogic() ? n"CADryRight" : n"CADryLeft", true, true);
    };
  };
  return wrapped;
}
@addMethod(ReloadEvents)
private final func CASetReloadDuration(value: Float) -> Void {
  if Equals(this.caReloadStat, gamedataStatType.EmptyReloadTime) {
    this.m_animReloadData.emptyDuration = value;
    this.m_animReloadSpeed.emptyReloadSpeed = this.GetReloadAnimSpeed(this.caReloadStat, this.m_weaponRecord);
  } else {
    this.m_animReloadData.loopDuration = value;
    this.m_animReloadSpeed.reloadSpeed = this.GetReloadAnimSpeed(this.caReloadStat, this.m_weaponRecord);
  };
  this.m_animReloadDataDirty = true;
  this.m_animReloadSpeedDirty = true;
}
@addMethod(ReloadEvents)
private final func CAEndFastReload(si: ref<StateGameScriptInterface>) -> Void {
  if !this.caFastReload { 
    return; 
  }
  this.caFastReload = false;
  this.CASetReloadDuration(si.GetStatsSystem().GetStatValue(Cast<StatsObjectID>(si.ownerEntityID), this.caReloadStat));
}
@wrapMethod(ReloadEvents)
public func OnStatChanged(ownerID: StatsObjectID, statType: gamedataStatType, diff: Float, value: Float) -> Void {
  if this.caFastReload && Equals(statType, this.caReloadStat) { 
    value *= this.caReloadFraction;
  };
  wrappedMethod(ownerID, statType, diff, value);
}
// restore vanilla duration (todo: test)
@wrapMethod(ReloadEvents)
private final func OnExitCleanup(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
  wrappedMethod(stateContext, scriptInterface);
  this.CAEndFastReload(scriptInterface);
}
@wrapMethod(ReloadEvents)
protected final func OnEnter(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
  let system = AwarenessSystem.Get(scriptInterface.GetGame());
  this.CAEndFastReload(scriptInterface);
  let press = stateContext.GetTemporaryBoolParameter(this.IsRightWeaponLogic() ? n"CADryRight" : n"CADryLeft");
  if press.valid && press.value && system.Ready(5) {
    let weapon = this.GetWeaponObject(scriptInterface);
    let duration = this.m_weaponHasAutoLoader ? this.m_animReloadData.loopDuration : this.m_animReloadData.emptyDuration;
    if duration > 0.0 && weapon.IsMagazineEmpty() && WeaponObject.HasAvailableAmmoInInventory(weapon) {
      this.caReloadStat = this.m_weaponHasAutoLoader ? gamedataStatType.ReloadTime : gamedataStatType.EmptyReloadTime;
      this.caFastReload = true;
      this.caReloadFraction = Training.RecoveryDuration(system.tier);
      this.CASetReloadDuration(duration * this.caReloadFraction);
    };
  };
  wrappedMethod(stateContext, scriptInterface);
  if this.caFastReload { 
    system.Spend(5); 
  };
}
@addField(gameHitEvent)
public let caDamageDisplayDelta: Float;
@wrapMethod(StatPoolsManager)
private final static func ApplyDamageToArmorSingle(hitEvent: ref<gameHitEvent>, dmgType: gamedataDamageType, out initialDamageValue: Float, forReal: Bool, valuesLost: script_ref<array<SDamageDealt>>) -> Void {
  wrappedMethod(hitEvent, dmgType, initialDamageValue, forReal, valuesLost);
  if !forReal || hitEvent.projectionPipeline || initialDamageValue <= 0.0 { 
    return; 
  };
  let source = hitEvent.attackData.GetInstigator();
  let target = hitEvent.target;
  if !target.IsPlayer() && (!IsDefined(source) || !source.IsPlayer()) { 
    return;
  };
  let system = AwarenessSystem.Get(target.GetGame());
  let pool = GameInstance.GetStatPoolsSystem(target.GetGame());
  let minimum = hitEvent.attackData.GetMinimumHealthPercent();
  if GameInstance.GetGodModeSystem(target.GetGame()).HasGodMode(target.GetEntityID(), gameGodModeType.Immortal) {
    minimum = MaxF(minimum, 1.0);
  };
  let healthID = Cast<StatsObjectID>(target.GetEntityID());
  let eligibleLoss = initialDamageValue;
  if minimum > 0.0 {
    let percent = pool.GetStatPoolValue(healthID, gamedataStatPoolType.Health);
    eligibleLoss = MinF(eligibleLoss, pool.ToPoints(healthID, gamedataStatPoolType.Health, MaxF(0.0, percent - minimum)));
  };
  if target.IsPlayer() && hitEvent.attackData.HasFlag(hitFlag.CannotKillPlayer) {
    let health = pool.GetStatPoolValue(healthID, gamedataStatPoolType.Health, false);
    if initialDamageValue > health { eligibleLoss = MinF(eligibleLoss, health - 1.0); };
  };
  if eligibleLoss <= 0.0 { 
    return; 
  };
  if target.IsPlayer() { 
    system.Interrupt(); 
  };
  let kind = hitEvent.attackData.GetAttackType();
  if !IsDefined(source) 
    || AttackData.IsDoT(hitEvent.attackData)
    || hitEvent.attackData.HasFlag(hitFlag.QuickHack) 
    || !(AttackData.IsRangedOrDirect(kind) 
    || AttackData.IsThrown(kind) 
    || AttackData.IsMelee(kind) 
    || AttackData.IsWhip(kind)) {
      return; 
  };
  if target.IsPlayer() && source != target && Equals(GameObject.GetAttitudeTowards(source, target), EAIAttitude.AIA_Hostile) {
    system.Contact(source);
    if system.Deflect(hitEvent) {
      initialDamageValue = eligibleLoss * (1.0 - Cast<Float>(Training.BonusPercent(system.tier)) / 100.0);
    };
  } else {
    if source.IsPlayer() 
      && (
      IsDefined(hitEvent.attackData.GetWeapon())
      || AttackData.IsMelee(kind) 
      || AttackData.IsThrown(kind) 
      || AttackData.IsWhip(kind)
      ) 
      && IsDefined(target as NPCPuppet) 
      && (
      target.GetEntityID() == system.studied || Equals(GameObject.GetAttitudeTowards(target, source), EAIAttitude.AIA_Hostile)
      ) {
        system.Contact(target);
        if system.Amplify(hitEvent) {
          let bonus: Float = initialDamageValue * Cast<Float>(Training.BonusPercent(system.tier)) / 100.0;
          initialDamageValue += bonus;
          hitEvent.caDamageDisplayDelta += bonus;
        };
    };
  };
}
@wrapMethod(DamageSystem)
public final func ConvertHitDataToDamageInfo(hitEvent: ref<gameHitEvent>) -> array<DamageInfo> {
  let result: array<DamageInfo> = wrappedMethod(hitEvent);
  if hitEvent.caDamageDisplayDelta > 0.0 && ArraySize(result) > 0 && result[0].damageValue > 0.0 {
    result[0].damageValue += hitEvent.caDamageDisplayDelta;
  };
  return result;
}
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
@addField(PlayerPuppet)
public let caKnockdown: TweakDBID;
@addField(StatusEffectEvents)
public let caFastRecovery: Bool;
@addField(StatusEffectEvents)
public let caRecoveryFraction: Float;
@addField(PlayerPuppet)
public let caRecoveryAnimFraction: Float;
@addField(StatusEffectEvents)
public let caRecoveryTotalDuration: Float;
@addField(StatusEffectEvents)
public let caRecoveryHitDirection: Vector4;
@addField(PlayerPuppet)
public let caRecoveryAnimation: wref<AnimFeature_StatusEffect>;
@wrapMethod(PlayerPuppet)
protected cb func OnStatusEffectApplied(evt: ref<ApplyStatusEffectEvent>) -> Bool {
  if Equals(evt.staticData.StatusEffectType().Type(), gamedataStatusEffectType.Knockdown) {
    this.caKnockdown = evt.isAppliedOnSpawn ? TDBID.None() : evt.staticData.GetID();
  };
  return wrappedMethod(evt);
}
@addMethod(KnockdownEvents)
private final func CATryFastRecovery(si: ref<StateGameScriptInterface>) -> Void {
  let system = AwarenessSystem.Get(si.GetGame());
  if !system.Ready(5) || !IsDefined(this.m_statusEffectRecord) { 
    return;
   };
  let id = this.m_statusEffectRecord.GetID();
  if system.player.caKnockdown != id { 
    return; 
  };
  let effects: array<ref<StatusEffect>>;
  let statuses = si.GetStatusEffectSystem();
  let ownerID = si.owner.GetEntityID();
  statuses.GetAppliedEffectsWithID(ownerID, id, effects);
  if ArraySize(effects) == 0 { 
    return; 
  }
  let effect = effects[0];
  let source = GameInstance.FindEntityByID(si.GetGame(), effect.GetInstigatorEntityID()) as GameObject;
  if !IsDefined(source) || NotEquals(GameObject.GetAttitudeTowards(source, si.owner), EAIAttitude.AIA_Hostile) { 
    return; 
  };
  let remaining = effect.GetRemainingDuration();
  if remaining == 0.0 { return; };
  let total = effect.GetTotalDuration();
  let fraction = Training.RecoveryDuration(system.tier);
  if remaining > 0.0 && !statuses.SetStatusEffectRemainingDuration(ownerID,id, remaining * fraction) {
    return; 
  };
  this.caRecoveryTotalDuration = total;
  this.caRecoveryHitDirection = effect.GetDirection();
  this.caFastRecovery = true;
  this.caRecoveryFraction = fraction;
  system.player.caRecoveryAnimFraction = fraction;
  system.player.caRecoveryAnimation = this.m_animFeatureStatusEffect;
  system.Spend(5);
}
@wrapMethod(KnockdownEvents)
protected func SendStatusEffectAnimDataToGraph(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, state: EKnockdownStates) -> Void {
  if Equals(state, EKnockdownStates.Land) && !this.m_bikeKnockdown && !this.caFastRecovery {
    this.CATryFastRecovery(scriptInterface);
  };
  wrappedMethod(stateContext, scriptInterface, state);
}
@wrapMethod(StatusEffectHelper)
public final static func PopulateStatusEffectAnimData(owner: ref<GameObject>, statusEffectRecord: wref<StatusEffect_Record>, state: EKnockdownStates, hitDirection: Vector4, out animData: ref<AnimFeature_StatusEffect>) -> Void {
  wrappedMethod(owner, statusEffectRecord, state, hitDirection, animData);
  if Equals(state, EKnockdownStates.Land) || Equals(state, EKnockdownStates.Recovery) {
    let player = owner as PlayerPuppet;
    if IsDefined(player) && IsDefined(animData) && animData == player.caRecoveryAnimation {
      animData.duration *= player.caRecoveryAnimFraction;
    };
  };
}
@wrapMethod(StatusEffectEvents)
private final func UpdateTimes(timeDelta: Float, const scriptInterface: ref<StateGameScriptInterface>) -> Void {
  if this.caFastRecovery { 
    timeDelta /= this.caRecoveryFraction;
  };
  wrappedMethod(timeDelta, scriptInterface);
}
@wrapMethod(StatusEffectEvents)
protected final const func GetStatusEffectRemainingDuration(const scriptInterface: ref<StateGameScriptInterface>, const stateContext: ref<StateContext>) -> Float {
  if this.caFastRecovery {
    return this.caRecoveryTotalDuration - this.m_timeInEffect;
  };
  return wrappedMethod(scriptInterface, stateContext);
}
@wrapMethod(StatusEffectEvents)
protected final const func GetStatusEffectHitDirection(const scriptInterface: ref<StateGameScriptInterface>) -> Vector4 {
  if this.caFastRecovery {
    return this.caRecoveryHitDirection;
  };
  return wrappedMethod(scriptInterface);
}
@wrapMethod(KnockdownEvents)
protected func CommonOnExit(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
  if this.caFastRecovery {
    let player = scriptInterface.owner as PlayerPuppet;
    if IsDefined(player) && player.caRecoveryAnimation == this.m_animFeatureStatusEffect {
      player.caRecoveryAnimation = null;
    };
    this.caFastRecovery = false;
  };
  wrappedMethod(stateContext, scriptInterface);
}
@wrapMethod(ShootEvents)
protected final func OnEnter(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
  AwarenessSystem.Get(scriptInterface.GetGame()).Interrupt();
  wrappedMethod(stateContext, scriptInterface);
}
@wrapMethod(DodgeAirEvents)
protected func OnEnter(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>) -> Void {
  AwarenessSystem.Get(scriptInterface.GetGame()).Interrupt();
  wrappedMethod(stateContext, scriptInterface);
}
@wrapMethod(DodgeEvents)
protected final func Dodge(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, isExhausted: Bool) -> Void {
  wrappedMethod(stateContext, scriptInterface, isExhausted);
  this.CAApplyManeuver(stateContext, scriptInterface, this.IsTouchingGround(scriptInterface));
}
@wrapMethod(DodgeEvents)
protected final func Dash(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, isExhausted: Bool, treatDashAsAirDash: Bool) -> Void {
  wrappedMethod(stateContext, scriptInterface, isExhausted, treatDashAsAirDash);
  this.CAApplyManeuver(stateContext, scriptInterface, !treatDashAsAirDash && this.IsTouchingGround(scriptInterface));
}
@wrapMethod(DodgeEvents)
protected final func LeapToTarget(stateContext: ref<StateContext>, scriptInterface: ref<StateGameScriptInterface>, target: wref<GameObject>) -> Void {
  AwarenessSystem.Get(scriptInterface.GetGame()).Interrupt();
  wrappedMethod(stateContext, scriptInterface, target);
}
@addMethod(DodgeEvents)
private final func CAApplyManeuver(ctx: ref<StateContext>, si: ref<StateGameScriptInterface>, ground: Bool) -> Void {
  let system: ref<AwarenessSystem> = AwarenessSystem.Get(si.GetGame());
  system.Interrupt();
  let impulse = ctx.GetTemporaryVectorParameter(n"impulse");
  if ground && impulse.valid && system.Maneuver() {
    this.AddImpulse(ctx, impulse.value * 1.23);
  };
}
class PreparationSector {
  public let name: ref<inkText>;
  public let description: String;
  public let icon: ref<inkImage>;
  public let price: ref<inkText>;
  public let check: ref<inkImage>;
  public let spent: ref<inkText>;
}
class PreparationPanel {
  public let draft: Int32;
  public let selected: Int32;
  private let root: ref<inkCanvas>;
  private let focus: ref<inkCanvas>;
  private let sectors: array<ref<PreparationSector>>;
  private let budgetLabel: ref<inkText>;
  private let balance: ref<inkText>;
  private let allocated: ref<inkText>;
  private let title: ref<inkText>;
  private let status: ref<inkText>;
  private let detail: ref<inkText>;
  private let toggleHint: ref<inkWidget>;
  private let confirmHint: ref<inkWidget>;
  private let tier: Int32;
  private let remaining: Int32;
  private let spent: Int32;
  private let underlying: array<wref<inkWidget>>;
  private let wasVisible: array<Bool>;
  //! 7 skills hardcoded
  public static func Step() -> Float = 360.0 / 7.0;
  public static func Slot(angle: Float) -> Int32 = FloorF(angle / PreparationPanel.Step() + 0.5) % 7;
  private static func DialLayer(controller: ref<RadialWheelController>, parent: ref<inkCanvas>, icon: TweakDBID, width: Float, height: Float, x: Float, y: Float, tint: CName, opacity: Float) -> ref<inkImage> {
    let image: ref<inkImage> = new inkImage();
    image.SetSize(width, height);
    image.SetContentHAlign(inkEHorizontalAlign.Fill);
    image.SetContentVAlign(inkEVerticalAlign.Fill);
    AwarenessUI.BindTint(image, tint);
    AwarenessUI.Center(image, parent, x, y);
    image.SetOpacity(opacity);
    InkImageUtils.RequestSetImage(controller, image, icon);
    return image;
  }
  private func AddSector(index: Int32, controller: ref<RadialWheelController>) -> Void {
    let degrees: Float = Cast<Float>(index) * PreparationPanel.Step();
    let angle: Float = Deg2Rad(degrees);
    let x: Float = 420.0 * SinF(angle);
    let y: Float = -420.0 * CosF(angle);
    let sector: ref<PreparationSector> = new PreparationSector();
    sector.icon = new inkImage();
    sector.icon.SetSize(100.0, 100.0);
    AwarenessUI.BindTint(sector.icon, n"MainColors.Red");
    AwarenessUI.Center(sector.icon, this.root, x, y - 72.0);
    let data = TweakDBInterface.GetStatusEffectRecord(Training.Record(index, 5)).UiData();
    InkImageUtils.RequestSetImage(controller, sector.icon, "UIIcon." + data.IconPath());
    sector.name = AwarenessUI.Label(this.root, x, y + 7.0, 34);
    sector.name.SetWrapping(true, 276.0);
    sector.name.SetText(GetLocalizedText(data.DisplayName()));
    sector.price = AwarenessUI.Label(this.root,x, y + 68.0, 42, n"MainColors.Blue");
    sector.price.SetText(IntToString(Training.Cost(index)));
    sector.check = PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareCheck", 27.0, 22.0, x + 31.0, y + 68.0, n"MainColors.Blue", 1.0);
    sector.spent = AwarenessUI.Label(this.root, x, y + 108.0, 29, n"MainColors.Yellow");
    sector.spent.SetText(AwarenessUI.Text("Spent"));
    ArrayPush(this.sectors, sector);
  }
  //! spawning from ext
  private func AddHint(controller: ref<RadialWheelController>, row: ref<inkHorizontalPanel>, action: CName, label: String) -> Void {
    let widget: ref<inkWidget> = controller.SpawnFromExternal(row, r"base\\gameplay\\gui\\common\\buttonhints.inkwidget", n"ButtonHintListItem");
    if !IsDefined(widget) { 
      return; 
    };
    let item = widget.GetController() as ButtonHintListItem;
    if !IsDefined(item) { 
      return; 
    };
    widget.SetFitToContent(true);
    widget.SetMargin(22.0, 0.0, 22.0, 0.0);
    item.SetData(action, label);
    if Equals(action, n"SelectWheelItem") {
      this.toggleHint = widget;
    } else {
      if Equals(action, n"CA_Prepare") { 
        this.confirmHint = widget;
      };
    };
  }
  public func Init(controller: ref<RadialWheelController>) -> Void {
    let parent: ref<inkCompoundWidget> = controller.GetRootCompoundWidget();
    let i = 0;
    while i < parent.GetNumChildren() {
      let child = parent.GetWidgetByIndex(i);
      ArrayPush(this.underlying, child);
      ArrayPush(this.wasVisible, child.IsVisible());
      child.SetVisible(false);
      i += 1;
    };
    this.root = new inkCanvas();
    this.root.SetAnchor(inkEAnchor.Fill);
    this.root.Reparent(parent);
    let shade: ref<inkRectangle> = new inkRectangle();
    shade.SetAnchor(inkEAnchor.Fill);
    AwarenessUI.BindTint(shade, n"MainColors.Black");
    shade.SetOpacity(0.4);
    shade.Reparent(this.root);
    PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareHub", 500.0, 500.0, 0.0, 0.0, n"MainColors.Black", 0.72);
    PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareRing", 1280.0, 1280.0, 0.0, 0.0, n"MainColors.Fullscreen_PrimaryBackgroundDarkest", 0.93);
    this.focus = new inkCanvas();
    this.focus.SetSize(1220.0, 1220.0);
    AwarenessUI.Center(this.focus, this.root, 0.0, 0.0);
    this.focus.SetRenderTransformPivot(0.5, 0.5);
    PreparationPanel.DialLayer(controller, this.focus, t"CombatAwareness.PrepareFocusFill", 512.5, 370.0, 0.0, -405.0, n"MainColors.Blue", 0.25);
    PreparationPanel.DialLayer(controller, this.focus, t"CombatAwareness.PrepareFocus", 540.0, 90.0, 0.0, -575.0, n"MainColors.Blue", 1.0);
    PreparationPanel.DialLayer(controller, this.focus, t"CombatAwareness.PreparePointer", 36.0, 18.0, 0.0, -236.0, n"MainColors.Blue", 1.0);
    PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareRim", 1280.0, 1280.0, 0.0, 0.0, n"MainColors.MildRed", 0.93);
    i = 0;
    while i < 7 {
      this.AddSector(i, controller);
      i += 1;
    };
    this.budgetLabel = AwarenessUI.Label(this.root, 0.0, 0.0, 38);
    this.balance = AwarenessUI.Label(this.root, 0.0, 0.0, 96, n"MainColors.Blue");
    this.allocated = AwarenessUI.Label(this.root, 0.0, 83.0, 32);
    PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareDetailsFill", 1720.0, 258.0, 0.0, 766.0, n"MainColors.Fullscreen_PrimaryBackgroundDarkest", 0.93);
    PreparationPanel.DialLayer(controller, this.root, t"CombatAwareness.PrepareDetailsBorder", 1720.0, 258.0, 0.0, 766.0, n"MainColors.MildRed", 0.93);
    this.title = AwarenessUI.Label(this.root, -814.0, 678.0, 43, n"MainColors.Blue");
    this.title.SetAnchorPoint(0.0, 0.5);
    this.status = AwarenessUI.Label(this.root, 814.0, 678.0, 36, n"MainColors.Yellow");
    this.status.SetAnchorPoint(1.0, 0.5);
    this.detail = AwarenessUI.Label(this.root, -814.0, 716.0, 36);
    this.detail.SetAnchorPoint(0.0, 0.0);
    this.detail.SetHorizontalAlignment(textHorizontalAlignment.Left);
    this.detail.SetWrapping(true, 1628.0);
    let row: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    row.SetFitToContent(true);
    AwarenessUI.Center(row, this.root, 0.0, 961.0);
    this.AddHint(controller, row, n"SelectWheelItem", AwarenessUI.Text("Add"));
    this.AddHint(controller, row, n"CA_Prepare", AwarenessUI.Text("Confirm"));
    this.AddHint(controller, row, n"CloseWheel", AwarenessUI.Text("Cancel"));
  }
  public func Close(parent: ref<inkCompoundWidget>) -> Void {
    parent.RemoveChild(this.root);
    let i = 0;
    while i < ArraySize(this.underlying) {
      if IsDefined(this.underlying[i]) { 
        this.underlying[i].SetVisible(this.wasVisible[i]); 
      };
      i += 1;
    };
  }
  public func Refresh(system: ref<AwarenessSystem>) -> Void {
    let used = Training.Total(this.draft);
    let budget = Training.Budget(system.tier);
    let wasOverBudget = this.remaining < 0;
    this.remaining = budget - used;
    this.spent = system.spent;
    let i = 0;
    while i < 7 {
      let sector = this.sectors[i];
      if this.tier != system.tier {
        let data = TweakDBInterface.GetStatusEffectRecord(Training.Record(i, system.tier)).UiData();
        sector.description = GetLocalizedText(data.Description());
      };
      let bit = Training.Bit(i);
      let assigned = (this.draft & bit) != 0;
      let available = assigned || Training.Cost(i) <= this.remaining;
      let opacity: Float = available ? 1.0 : 0.25;
      sector.icon.SetOpacity(opacity);
      sector.name.SetOpacity(opacity);
      sector.price.SetOpacity(opacity);
      sector.check.SetVisible(assigned);
      sector.spent.SetVisible(assigned && (this.spent & bit) != 0);
      i += 1;
    };
    let excess = this.remaining < 0;
    this.budgetLabel.SetText(AwarenessUI.Text(excess ? "OverBudget" : "Points"));
    if this.tier == 0 || NotEquals(excess, wasOverBudget) {
      let balanceY: Float = excess ? 0.0 : 34.5;
      this.budgetLabel.SetTranslation(0.0, balanceY - 78.0);
      this.balance.SetTranslation(0.0, balanceY);
      this.allocated.SetVisible(excess);
      this.budgetLabel.BindProperty(n"tintColor", excess ? n"MainColors.Yellow" : n"MainColors.White");
      this.balance.BindProperty(n"tintColor", excess ? n"MainColors.Yellow" : n"MainColors.Blue");
    };
    this.balance.SetText(excess ? IntToString(-this.remaining) : IntToString(this.remaining) + " / " + IntToString(budget));
    this.tier = system.tier;
    if excess {
      let line = StrReplace(AwarenessUI.Text("Allocated"), "{used}", IntToString(used));
      this.allocated.SetText(StrReplace(line, "{budget}", IntToString(budget)));
    };
    if IsDefined(this.confirmHint) { 
      this.confirmHint.SetOpacity(excess ? 0.25 : 1.0); 
    };
    this.Focus(this.selected);
  }
  public func Focus(slot: Int32) -> Void {
    this.selected = slot;
    this.focus.SetRotation(Cast<Float>(slot) * PreparationPanel.Step());
    let sector = this.sectors[slot];
    let bit = Training.Bit(slot);
    let cost = Training.Cost(slot);
    let assigned = (this.draft & bit) != 0;
    let missing = cost - this.remaining;
    let message: String;
    if assigned && (this.spent & bit) != 0 {
      message = AwarenessUI.Text("Spent");
    } else {
      if !assigned && missing > 0 {
        message = StrReplace(AwarenessUI.Text("Missing"), "{points}", IntToString(missing));
      };
    };
    this.title.SetText(sector.name.GetText() + "  |  " + IntToString(cost));
    this.status.SetText(message);
    this.detail.SetText(sector.description);
    if IsDefined(this.toggleHint) {
      (this.toggleHint.GetController() as ButtonHintListItem).SetData(n"SelectWheelItem", AwarenessUI.Text(assigned ? "Remove" : "Add"));
      this.toggleHint.SetOpacity(assigned || missing <= 0 ? 1.0 : 0.25);
    };
  }
}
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
class PreparedShot {
  private let firstHit: wref<gameHitEvent>;
  private let source: EntityID;
  private let target: EntityID;
  private let weapon: EntityID;
  private let pelletTime: Float;
  public static func FromHit(hit: ref<gameHitEvent>) -> ref<PreparedShot> {
    let shot: ref<PreparedShot> = new PreparedShot();
    let data = hit.attackData;
    shot.firstHit = hit;
    shot.source = data.GetInstigator().GetEntityID();
    shot.target = hit.target.GetEntityID();
    let weapon = data.GetWeapon();
    if IsDefined(weapon) && AttackData.IsRangedOrDirect(data.GetAttackType()) && weapon.IsRanged() {
      shot.weapon = weapon.GetEntityID();
      if GameInstance.GetStatsSystem(hit.target.GetGame()).GetStatValue(Cast<StatsObjectID>(shot.weapon), gamedataStatType.ProjectilesPerShot) > 1.0 {
        shot.pelletTime = data.GetAttackTime();
      };
    };
    return shot;
  }
  public func Matches(hit: ref<gameHitEvent>) -> Bool {
    if hit.target.GetEntityID() != this.target { 
      return false; 
    }
    if this.firstHit == hit { 
      return true; 
    }
    let data = hit.attackData;
    return this.pelletTime > 0.0 && this.pelletTime == data.GetAttackTime()
      && AttackData.IsRangedOrDirect(data.GetAttackType()) 
      && IsDefined(data.GetWeapon())
      && this.weapon == data.GetWeapon().GetEntityID() 
      && this.source == data.GetInstigator().GetEntityID();
  }
}
@addField(BaseScriptableAction)
private let caPaying: Bool;
@addField(BaseScriptableAction)
private let caQuotedPayment: Int32;
@wrapMethod(BaseScriptableAction)
public func PayCost(opt checkForOverclockedState: Bool) -> Bool {
  if !IsDefined(this as PuppetAction) || !IsDefined(this.GetExecutor() as PlayerPuppet) {
    return wrappedMethod(checkForOverclockedState);
  };
  this.caPaying = true;
  this.caQuotedPayment = -1;
  let paid = wrappedMethod(checkForOverclockedState);
  this.caPaying = false;
  if paid && this.caQuotedPayment >= 0 && this.paymentQuantity == this.caQuotedPayment {
    AwarenessSystem.Get(this.GetExecutor().GetGame()).Spend(6);
  };
  return paid;
}
@wrapMethod(BaseScriptableAction)
public func GetCost() -> Int32 {
  let price: Int32 = wrappedMethod();
  if price <= 0 || !IsDefined(this as PuppetAction) || !IsDefined(this.GetExecutor() as PlayerPuppet) { 
    return price; 
  };
  let target = this.GetRequesterID();
  if !EntityID.IsDefined(target) { 
    target = PersistentID.ExtractEntityID(this.GetPersistentID()); 
  };
  let system = AwarenessSystem.Get(this.GetExecutor().GetGame());
  if !EntityID.IsDefined(target) 
    || target != system.studied
    || !system.Ready(6)
    || NotEquals(this.GetObjectActionRecord().ObjectActionType().Type(), gamedataObjectActionType.PuppetQuickHack) { 
      return price; 
  };
  let ram = this.m_costComponents[0] as StatPoolCost_Record;
  if !IsDefined(ram) || NotEquals(ram.StatPool().StatPoolType(), gamedataStatPoolType.Memory) { 
    return price; 
  };
  let minimum = ram.GetCostModsCount() > 0 ? 2 : 0;
  if ArraySize(this.m_costComponents) > 1 {
    let costMods: array<wref<StatModifier_Record>>;
    BaseScriptableAction.GetCostMods(this.m_costComponents, costMods);
    minimum = ArraySize(costMods) > 0 ? 2 : 0;
  };
  let discount: Int32 = Min(4, (price * Training.BonusPercent(system.tier) + 99) / 100);
  let discounted: Int32 = Max(minimum, price - discount);
  if discounted >= price { 
    return price; 
  };
  if QuickHackableHelper.IsOverclockedStateActive(this.GetExecutor())
    && GameInstance.GetStatPoolsSystem(this.GetExecutor().GetGame()).GetStatPoolValue(Cast<StatsObjectID>(this.GetExecutor().GetEntityID()), gamedataStatPoolType.Memory, false) < Cast<Float>(discounted) { 
      return price;
  };
  if this.caPaying { 
    this.caQuotedPayment = discounted; 
  };
  return discounted;
}
public abstract class ReconSignal {
  public static func Show(system: ref<AwarenessSystem>, source: ref<GameObject>, key: String) -> Void {
    let player: ref<PlayerPuppet> = system.player;
    let delta = source.GetWorldPosition() - player.GetWorldPosition();
    let angle = AngleNormalize180(Vector4.Heading(delta) - Vector4.Heading(player.GetWorldForward()));
    let dir = AbsF(angle) < 45.0 ? "Ahead" : (AbsF(angle) > 135.0 ? "Behind" : (angle > 0.0 ? "Left" : "Right"));
    let msg: SimpleScreenMessage;
    let sourceName = GetLocalizedText(source.GetDisplayName());
    msg.message = AwarenessUI.Text(key) + " · " + AwarenessUI.Text(dir) + " " + IntToString(RoundF(Vector4.Length(delta))) + " " + AwarenessUI.Text("Metres");
    if AbsF(delta.Z) > 2.0 { 
      msg.message += " " + AwarenessUI.Text(delta.Z > 0.0 ? "Above" : "Below"); 
    };
    if IsStringValid(sourceName) { 
      msg.message += " · " + sourceName; 
    };
    msg.duration = 3.0;
    msg.isShown = true;
    let def: ref<UI_NotificationsDef> = GetAllBlackboardDefs().UI_Notifications;
    GameInstance.GetBlackboardSystem(player.GetGame()).Get(def).SetVariant(def.OnscreenMessage, ToVariant(msg), true);
  }
}
class ScannerCaption {
  private let row: ref<inkHorizontalPanel>;
  private let label: ref<inkText>;
  private let value: String;
  public static func Create(parent: ref<inkCompoundWidget>) -> ref<ScannerCaption> {
    let caption: ref<ScannerCaption> = new ScannerCaption();
    caption.row = new inkHorizontalPanel();
    caption.row.SetSize(0.0, 0.0);
    caption.row.SetFitToContent(true);
    AwarenessUI.Center(caption.row, parent, 0.0, 132.0);
    caption.row.SetAnchorPoint(0.5, 1.0);
    caption.row.SetVisible(false);
    let block: ref<inkFlex> = new inkFlex();
    block.SetHAlign(inkEHorizontalAlign.Left);
    block.SetVAlign(inkEVerticalAlign.Center);
    block.Reparent(caption.row);
    let shade = new inkRectangle();
    shade.SetSize(0.0, 30.0);
    shade.SetHAlign(inkEHorizontalAlign.Fill);
    shade.SetVAlign(inkEVerticalAlign.Fill);
    AwarenessUI.BindTint(shade, n"MainColors.Black");
    shade.SetOpacity(0.8);
    shade.Reparent(block);
    AwarenessUI.Corners(block, 14.0, 3.0, n"MainColors.Blue");
    caption.label = AwarenessUI.Label(block, 0.0, 0.0, 32);
    caption.label.SetAnchor(inkEAnchor.TopLeft);
    caption.label.SetAnchorPoint(0.0, 0.0);
    caption.label.SetSize(0.0, 0.0);
    caption.label.SetHAlign(inkEHorizontalAlign.Left);
    caption.label.SetVAlign(inkEVerticalAlign.Center);
    caption.label.SetMargin(16.0, 6.0, 16.0, 6.0);
    caption.label.SetWrapping(true, 625.0);
    return caption;
  }
  public func SetText(value: String) -> Void {
    if Equals(value, this.value) { 
      return; 
    };
    this.value = value;
    this.row.SetVisible(false);
    this.label.SetText(value);
    if IsStringValid(value) { 
      this.row.SetVisible(true); 
    };
  }
}
@addField(scannerDetailsGameController)
private let caCaption: ref<ScannerCaption>;
@addField(scannerDetailsGameController)
private let caHint: ref<inkWidget>;
@addField(scannerDetailsGameController)
private let caHintKey: CName;
@addField(scannerDetailsGameController)
private let caHintParent: wref<inkCompoundWidget>;
@addField(scannerDetailsGameController)
private let caObserver: ref<ScannerObservation>;
@addField(scannerDetailsGameController)
private let caTimer: DelayID;
@addField(scannerDetailsGameController)
private let caSubject: EntityID;
@addField(scannerDetailsGameController)
private let caYaw: Float;
@addField(scannerDetailsGameController)
private let caReportSubject: EntityID;
@addField(scannerDetailsGameController)
private let caReportRevision: Int32;
@addField(scannerDetailsGameController)
private let caReported: Bool;
@wrapMethod(QuickhacksListGameController)
protected cb func OnInitialize() -> Bool {
  let result: Bool = wrappedMethod();
  AwarenessSystem.Get(this.m_gameInstance).scannerHintRow = 
    this.GetRootCompoundWidget().GetWidgetByPathName(n"input_container/input_hint") as inkCompoundWidget;
  return result;
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnPlayerAttach(player: ref<GameObject>) -> Bool {
  let result: Bool = wrappedMethod(player);
  if !IsDefined(this.caCaption) {
    let root = this.GetRootCompoundWidget();
    this.caCaption = ScannerCaption.Create(root);
    this.caHint = this.SpawnFromExternal(root, r"base\\gameplay\\gui\\common\\buttonhints.inkwidget", n"ButtonHintListItem");
    if IsDefined(this.caHint) {
      this.caHint.SetFitToContent(true);
      this.caHint.SetVisible(false);
    };
  }
  player.RegisterInputListener(this, n"CA_Study");
  AwarenessSystem.Get(player.GetGame()).scanner = this;
  this.CAObserve();
  return result;
}
@addMethod(scannerDetailsGameController)
protected cb func OnPlayerDetach(player: ref<GameObject>) -> Bool {
  player.UnregisterInputListener(this, n"CA_Study");
  let system = AwarenessSystem.Get(player.GetGame());
  if system.scanner == this { 
    system.scanner = null; 
  };
  GameInstance.GetDelaySystem(player.GetGame()).CancelCallback(this.caTimer);
  if IsDefined(this.caHint) {
    this.caHint.SetVisible(false);
    this.caHint.Reparent(this.GetRootCompoundWidget());
  };
  this.caHintParent = null;
  this.caHintKey = n"";
  this.caSubject = EntityID();
  this.caReportSubject = EntityID();
  if IsDefined(this.caCaption) {
    this.caCaption.SetText("");
  };
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnUnitialize() -> Bool {
  if IsDefined(this.caHintParent) { 
    this.caHintParent.RemoveChild(this.caHint); 
  };
  if IsDefined(this.m_player) {
    this.m_player.UnregisterInputListener(this, n"CA_Study");
    GameInstance.GetDelaySystem(this.m_player.GetGame()).CancelCallback(this.caTimer);
  };
  return wrappedMethod();
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnQuickHackPanelOpened(value: Bool) -> Bool {
  let result: Bool = wrappedMethod(value);
  this.CAObserve();
  return result;
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnScannedObjectTypeChanged(value: Int32) -> Bool {
  let result: Bool = wrappedMethod(value);
  this.CAObserve();
  return result;
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnScannedObjectChanged(value: EntityID) -> Bool {
  let result: Bool = wrappedMethod(value);
  this.CAObserve();
  return result;
}
@wrapMethod(scannerDetailsGameController)
protected cb func OnScanningStateChanged(value: Variant) -> Bool {
  let result: Bool = wrappedMethod(value);
  this.CAObserve();
  return result;
}
@addMethod(scannerDetailsGameController)
private final func CACardTarget() -> ref<GameObject> {
  if !IsDefined(this.m_player) 
    || !IsDefined(this.m_scannedObject)
    || NotEquals(HUDManager.GetActiveMode(this.m_player.GetGame()), ActiveMode.FOCUS) { 
      return null; 
  };
  let bb = this.GetBlackboardSystem().Get(GetAllBlackboardDefs().UI_Scanner);
  if bb.GetEntityID(GetAllBlackboardDefs().UI_Scanner.ScannedObject) == this.m_scannedObject.GetEntityID() {
    return this.m_scannedObject;
  };
  return null;
}
@addMethod(scannerDetailsGameController)
protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
  if Equals(ListenerAction.GetName(action), n"CA_Study") && ListenerAction.IsButtonJustPressed(action) {
    let target = this.CACardTarget() as NPCPuppet;
    if IsDefined(this.m_player) && AwarenessSystem.Get(this.m_player.GetGame()).tier > 0 && Training.CanStudy(target, this.m_player) {
      let system = AwarenessSystem.Get(this.m_player.GetGame());
      system.ToggleStudy(target);
      if system.Ready(6) {
        QuickhackModule.RequestRefreshQuickhackMenu(this.m_player.GetGame(), target.GetEntityID());
      };
      this.CAObserve();
      return true;
    };
  }
  return false;
}
@addMethod(scannerDetailsGameController)
public final func CAObserve() -> Void {
  if !IsDefined(this.caCaption) || !IsDefined(this.m_player) { 
    return; 
  };
  let delays = GameInstance.GetDelaySystem(this.m_player.GetGame());
  delays.CancelCallback(this.caTimer);
  let text: String;
  let hint: CName;
  let previous = this.caSubject;
  let system = AwarenessSystem.Get(this.m_player.GetGame());
  let target: ref<GameObject>;
  if system.tier > 0 { 
    target = this.CACardTarget(); 
  };
  if IsDefined(target) {
    this.caSubject = target.GetEntityID();
    let npc = target as NPCPuppet;
    let camera = target as SurveillanceCamera;
    let recon = system.Ready(0);
    if Training.CanStudy(npc, this.m_player) {
      let selected: Bool = system.studied == this.caSubject;
      hint = selected ? n"Mod-CombatAwareness-ClearStudy" : n"Mod-CombatAwareness-Study";
      if selected { 
        text = AwarenessUI.Text("Studied"); 
      };
      if recon {
        let link = npc.GetDeviceLink();
        let key = "Offline";
        if IsDefined(link) && link.IsConnected() && !link.AreOutgoingEventsSuppressed() {
          let net = link.GetSecuritySystem();
          if IsDefined(net) && !net.IsRestarting() && !net.IsUnpowered() && !net.IsDisabled() {
            key = StatusEffectSystem.ObjectHasStatusEffectWithTag(npc, n"CommsNoiseJam") ? "Jammed" : "Connected";
          };
        };
        if IsStringValid(text) { text += "  ·  "; };
        text += AwarenessUI.Text(key);
      };
    };
    if IsDefined(camera) && recon {
      let rotation = camera.GetRotationFromSlotRotation();
      let yaw = rotation.Yaw;
      if previous == this.caSubject {
        let delta = AngleNormalize180(yaw - this.caYaw);
        text = AwarenessUI.Text(AbsF(delta) < 0.15 ? "Stationary" : (delta > 0.0 ? "TurnLeft" : "TurnRight"));
      };
      this.caYaw = yaw;
    };
    if (IsDefined(npc) || IsDefined(camera)) && recon {
      if this.caReportSubject != this.caSubject || this.caReportRevision != system.reportRevision {
        this.caReportSubject = this.caSubject;
        this.caReportRevision = system.reportRevision;
        this.caReported = system.HasReport(this.caSubject);
      };
      let suffix: String;
      if this.caReported {
        if IsDefined(npc) && system.studied == this.caSubject {
          suffix = "\n";
        } else {
          suffix = "  ·  ";
        };
        if IsStringValid(text) {
          text +=suffix;
        };
        text += AwarenessUI.Text("Sent");
      };
    };
    if IsDefined(npc) || IsDefined(camera) {
      if !IsDefined(this.caObserver) { 
        this.caObserver = new ScannerObservation(); 
        this.caObserver.hud = this; 
      };
      this.caTimer = delays.DelayCallback(this.caObserver, 0.4);
    };
  } else {
    this.caSubject = EntityID();
  };
  this.caCaption.SetText(text);
  this.CAUpdateHint(hint);
}
@addMethod(scannerDetailsGameController)
private final func CAUpdateHint(key: CName) -> Void {
  if !IsDefined(this.caHint) { 
    return; 
  };
  if NotEquals(this.caHintKey, key) {
    this.caHintKey = key;
    this.caHint.SetVisible(IsNameValid(key));
    if IsNameValid(key) {
      (this.caHint.GetController() as ButtonHintListItem).SetData(n"CA_Study", GetLocalizedTextByKey(key));
    };
  };
  if !IsNameValid(key) { 
    return; 
  };
  let root: wref<inkCompoundWidget> = this.GetRootCompoundWidget();
  let panel: wref<inkCompoundWidget> = this.m_isQuickHackPanelOpened ? AwarenessSystem.Get(this.m_player.GetGame()).scannerHintRow : null;
  let parent: wref<inkCompoundWidget> = IsDefined(panel) ? panel : root;
  if (this.caHintParent == parent){ 
    return; 
  };
  this.caHintParent = parent;
  if this.caHint.GetParentWidget() != parent { 
    this.caHint.Reparent(parent); 
  };
  if IsDefined(panel) {
    this.caHint.SetAnchor(inkEAnchor.TopLeft);
    this.caHint.SetAnchorPoint(Vector2(0.0, 0.0));
    this.caHint.SetTranslation(Vector2(0.0, 0.0));
  } else {
    this.caHint.SetAnchor(inkEAnchor.Centered);
    this.caHint.SetAnchorPoint(Vector2(0.5, 0.5));
    this.caHint.SetTranslation(Vector2(0.0, 178.0));
  };
}
class ScannerObservation extends DelayCallback {
  public let hud: wref<scannerDetailsGameController>;
  public func Call() -> Void {
    if IsDefined(this.hud) { 
      this.hud.CAObserve(); 
    };
  }
}
@addMethod(SensorDevice)
private final func CACanDetectPlayer(target: ref<GameObject>) -> Bool {
  let ps = this.GetDevicePS();
  if ps.IsControlledByPlayer() || !ps.GetBehaviourCanDetectIntruders() || ps.IsBroken() { 
    return false; 
  };
  let attitude = this.GetAttitudeTowards(target);
  return Equals(attitude, EAIAttitude.AIA_Hostile) 
    || (NotEquals(attitude, EAIAttitude.AIA_Friendly) 
    && this.SetAsIntrestingTarget(target));
}
@wrapMethod(SensorDevice)
protected cb func OnDetectionRiseEvent(evt: ref<DetectionRiseEvent>) -> Bool {
  if IsDefined(this as SurveillanceCamera) 
    && evt.isVisible && evt.target.IsPlayer() 
    && !this.m_isPLAYERSAFETargetLock
    && !IsDefined(this.m_currentlyFollowedTarget) 
    && !this.GetDevicePS().IsInFollowMode()
    && this.GetDetectionFactor() >= 0.0 && this.CACanDetectPlayer(evt.target) {
      let system = AwarenessSystem.Get(this.GetGame());
      system.Contact(this);
      if system.Ready(0) { 
        ReconSignal.Show(system, this, "Detecting"); 
      };
  };
  return wrappedMethod(evt);
}
@wrapMethod(SecuritySystemControllerPS)
public final const func ReportPotentialSituation(input: ref<SecuritySystemInput>) -> Bool {
  let accepted: Bool = wrappedMethod(input);
  if IsDefined(input.GetWhoBreached() as PlayerPuppet) 
    && IsDefined(input.GetNotifierHandle())
    && (Equals(input.GetNotificationType(), ESecurityNotificationType.COMBAT) 
    || Equals(input.GetNotificationType(), ESecurityNotificationType.DEFAULT)) {
      let system = AwarenessSystem.Get(this.GetGameInstance());
      let source = input.GetNotifierHandle().GetOwnerEntityWeak() as GameObject;
      if IsDefined(source as NPCPuppet) || IsDefined(source as SurveillanceCamera) {
        let id = source.GetEntityID();
        if accepted {
          if system.RecordReport(id) && system.Ready(0) { 
            ReconSignal.Show(system, source, "Sent"); 
          };
        } else {
          if system.Ready(0) && !system.HasReport(id) { 
            ReconSignal.Show(system, source, "Attempt"); 
          };
        };
      };
  };
  return accepted;
}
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
public abstract class Training {
  public static func BonusPercent(tier: Int32) -> Int32 {
    switch tier {
      case 2: return 20;
      case 3:
      case 4: return 22;
      case 5: return 25;
    };
    return 0;
  }
  public static func RecoveryDuration(tier: Int32) -> Float {
    switch tier {
      case 2: return 0.60;
      case 3:
      case 4: return 0.55;
      case 5: return 0.50;
    }
    return 1.0;
  }
  public static func ReactionWindow() -> TweakDBID = t"CombatAwareness.InitiativeReactionWindow";
  public static func ReactionSeconds() -> Float = TweakDBInterface.GetFloat(t"CombatAwareness.ReactionDuration.value", 3.0);
  public static func CanStudy(npc: ref<NPCPuppet>, player: ref<GameObject>) -> Bool {
    if !IsDefined(npc) || !npc.IsActive() || !IsDefined(player) { 
      return false; 
    }
    let attitude: EAIAttitude = npc.GetAttitudeTowards(player);
    return Equals(attitude, EAIAttitude.AIA_Hostile) || (npc.IsAggressive() && NotEquals(attitude, EAIAttitude.AIA_Friendly));
  }
  public static func Record(slot: Int32, tier: Int32) -> TweakDBID {
    let id: TweakDBID = Training.BaseRecord(slot);
    if slot >= 2 {
      if tier == 2 { 
        return id + t"T2"; 
      };
      if tier == 3 || tier == 4 { 
        return id + t"T3"; 
      };
    };
    return id;
  }
  private static func BaseRecord(slot: Int32) -> TweakDBID {
    switch slot {
      case 0: return t"CombatAwareness.ThreatDetection";
      case 1: return t"CombatAwareness.InitiativeReaction";
      case 2: return t"CombatAwareness.PrecisionAttack";
      case 3: return t"CombatAwareness.SpotWeakness";
      case 4: return t"CombatAwareness.DamageDeflection";
      case 5: return t"CombatAwareness.FumbleRecovery";
      case 6: return t"CombatAwareness.PreparedScript";
    }
    return TDBID.None();
  }
  public static func Slot(id: TweakDBID) -> Int32 {
    switch id {
      case t"CombatAwareness.ThreatDetection": return 0;
      case t"CombatAwareness.InitiativeReaction": return 1;
      case t"CombatAwareness.InitiativeReactionWindow": return 1;
      case t"CombatAwareness.PrecisionAttackT2":
      case t"CombatAwareness.PrecisionAttackT3":
      case t"CombatAwareness.PrecisionAttack": return 2;
      case t"CombatAwareness.SpotWeaknessT2":
      case t"CombatAwareness.SpotWeaknessT3":
      case t"CombatAwareness.SpotWeakness": return 3;
      case t"CombatAwareness.DamageDeflectionT2":
      case t"CombatAwareness.DamageDeflectionT3":
      case t"CombatAwareness.DamageDeflection": return 4;
      case t"CombatAwareness.FumbleRecoveryT3":
      case t"CombatAwareness.FumbleRecoveryT2":
      case t"CombatAwareness.FumbleRecovery": return 5;
      case t"CombatAwareness.PreparedScriptT2":
      case t"CombatAwareness.PreparedScriptT3":
      case t"CombatAwareness.PreparedScript": return 6;
    };
    return -1;
  }
  public static func Cost(slot: Int32) -> Int32 {
    if slot < 2 { return 1; };
    if slot == 2 { return 3; };
    return 2;
  }
  // current scale: uncommon and rare - 4, epic - 5, legendary - 6
  public static func Budget(tier: Int32) -> Int32 {
    switch tier {
      case 2:
      case 3: return 4;
      case 4: return 5;
      case 5: return 6;
    };
    return 0;
  }
  // seven sectors, each one is pow(2, n)
  public static func Bit(slot: Int32) -> Int32 {
    switch slot {
      case 0: return 1;
      case 1: return 2;
      case 2: return 4;
      case 3: return 8;
      case 4: return 16;
      case 5: return 32;
      case 6: return 64;
    };
    return 0;
  }
  public static func Total(mask: Int32) -> Int32 {
    let i = 0;
    let total = 0;
    while i < 7 {
      if (mask & (Training.Bit(i))) != 0 { 
        total += Training.Cost(i); 
      }
      i += 1;
    };
    return total;
  }
}
