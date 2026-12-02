module CombatAwareness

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
