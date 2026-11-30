module CarDealer.Utils

public func CarDealerLog(str: String) -> Void {
  // ModLog(n"Dealer", s"Vehicles: \(str)");
}

public class DealerTexts {
  public static func NoDeals1() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-No-Deals1")
  public static func NoDeals2() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-No-Deals2")
  public static func SponsoredBy() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Sponsored")
  public static func NoCred() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Cred")
  public static func NoMoni() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Eddies")
  public static func Buy() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Buy")
  public static func TradeFailed() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Trade-Failed")
  public static func TradePending() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Trade-Pending")
  public static func TradeReview() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Trade-Review")
  public static func PendingStatus() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Trade-Pending-Status")
  public static func ReviewStatus() -> String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Trade-Review-Status")
}

public class DealerWidgets {
  public static func Color(widget: ref<inkWidget>, color: CName) {
    widget.SetStyle(r"base\\gameplay\\gui\\common\\main_colors.inkstyle");
    widget.BindProperty(n"tintColor", color);
  }

  public static func Canvas(parent: ref<inkCompoundWidget>, name: CName, x: Float, y: Float, width: Float, height: Float) -> ref<inkCanvas> {
    let canvas: ref<inkCanvas> = new inkCanvas();
    canvas.SetName(name);
    canvas.SetChildOrder(inkEChildOrder.Forward);
    canvas.SetSize(width, height);
    canvas.SetMargin(x, y, 0.0, 0.0);
    canvas.Reparent(parent, -1);
    return canvas;
  }

  public static func Fill(parent: ref<inkCompoundWidget>, color: CName, opacity: Float) -> ref<inkRectangle> {
    let rect: ref<inkRectangle> = new inkRectangle();
    rect.SetAnchor(inkEAnchor.Fill);
    DealerWidgets.Color(rect, color);
    rect.SetOpacity(opacity);
    rect.Reparent(parent, 0);
    return rect;
  }

  public static func Text(parent: ref<inkCompoundWidget>, value: String, size: Int32, color: CName) -> ref<inkText> {
    return DealerWidgets.Text(parent, value, size, color, n"Semi-Bold");
  }

  public static func Text(parent: ref<inkCompoundWidget>, value: String, size: Int32, color: CName, style: CName) -> ref<inkText> {
    let label: ref<inkText> = new inkText();
    label.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
    label.SetFontStyle(style);
    label.SetFontSize(size);
    label.SetText(value);
    label.SetFitToContent(true);
    DealerWidgets.Color(label, color);
    label.Reparent(parent, -1);
    return label;
  }

  public static func Image(parent: ref<inkCompoundWidget>, size: Vector2) -> ref<inkImage> {
    let image: ref<inkImage> = new inkImage();
    DealerWidgets.Center(image);
    image.SetSize(size);
    image.SetFitToContent(false);
    image.SetContentHAlign(inkEHorizontalAlign.Fill);
    image.SetContentVAlign(inkEVerticalAlign.Fill);
    image.Reparent(parent, -1);
    return image;
  }

  public static func Center(widget: ref<inkWidget>) {
    widget.SetAnchor(inkEAnchor.Centered);
    widget.SetAnchorPoint(0.5, 0.5);
  }

  public static func PlayMenuSound(eventName: CName) {
    let player: ref<PlayerPuppet> = GetPlayer(GetGameInstance());
    if IsDefined(player) { 
      GameObject.PlaySoundEvent(player, eventName); 
    };
  }

  public static func Money(amount: Int32) -> String {
    let number = ToString(amount);
    let offset = StrLen(number) - 3;
    while offset > 0 {
      number = StrLeft(number, offset) + " " + StrRight(number, StrLen(number) - offset);
      offset -= 3;
    };
    return GetLocalizedTextByKey(n"Common-Characters-EuroDollar") + " " + number;
  }

  public static func Scroll(parent: ref<inkCompoundWidget>, out body: ref<inkVerticalPanel>) -> ref<inkScrollController> {
    // area
    let area: ref<inkScrollArea> = new inkScrollArea();
    area.SetAnchor(inkEAnchor.Fill);
    area.SetMargin(0.0, 0.0, 12.0, 0.0);
    area.fitToContentDirection = inkFitToContentDirection.Horizontal;
    area.SetUseInternalMask(true);
    area.Reparent(parent);
    body = new inkVerticalPanel();
    body.SetFitToContent(true);
    body.Reparent(area);
    // scroll bar
    let track: ref<inkCanvas> = new inkCanvas();
    track.SetAnchor(inkEAnchor.RightFillVerticaly);
    track.SetWidth(8.0);
    track.SetInteractive(true);
    track.Reparent(parent);
    // thumb
    let thumb: ref<inkRectangle> = new inkRectangle();
    thumb.SetSize(8.0, 46.0);
    thumb.SetInteractive(true);
    thumb.Reparent(track);
    //
    let slider = new inkSliderController();
    slider.slidingAreaRef = inkWidgetRef.Create(track);
    slider.handleRef = inkWidgetRef.Create(thumb);
    slider.direction = inkESliderDirection.Vertical;
    slider.autoSizeHandle = true;
    slider.minHandleSize = 46.0;
    slider.Setup(0, 1, 0, 0);
    track.AttachController(slider);
    slider.SetCarDealerThumbStyle();
    // controller
    let scroll = new inkScrollController();
    scroll.ScrollArea = inkScrollAreaRef.Create(area);
    scroll.VerticalScrollBarRef = inkWidgetRef.Create(track);
    scroll.autoHideVertical = true;
    parent.AttachController(scroll);

    return scroll;
  }
}

@addMethod(inkSliderController)
public final func SetCarDealerThumbStyle() {
  this.m_defaultColor = n"MainColors.Grey";
  let thumb = inkWidgetRef.Get(this.GetHandleRef());
  DealerWidgets.Color(thumb, this.m_defaultColor);
  thumb.SetWidth(8.0);
}

public class DealerStatus extends IScriptable {
  private let root: wref<inkCanvas>;
  private let icon: wref<inkImage>;
  private let label: wref<inkText>;
  private let part: CName;

  public static func Create(parent: ref<inkCompoundWidget>, x: Float, y: Float, width: Float, height: Float, size: Int32) -> ref<DealerStatus> {
    let status: ref<DealerStatus> = new DealerStatus();
    status.root = DealerWidgets.Canvas(parent, n"TradeStatus", x, y, width, height);
    status.root.SetVisible(false);

    let line: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    line.SetFitToContent(true);
    DealerWidgets.Center(line);
    line.Reparent(status.root);

    let icon: ref<inkImage> = new inkImage();
    icon.SetSize(48.0, 48.0);
    icon.SetVAlign(inkEVerticalAlign.Center);
    icon.Reparent(line);

    status.icon = icon;
    status.label = DealerWidgets.Text(line, "", size, n"MainColors.White");
    status.label.SetVAlign(inkEVerticalAlign.Center);
    status.label.SetOverflowPolicy(textOverflowPolicy.None);
    status.label.SetMargin(12.0, 0.0, 0.0, 0.0);
    status.label.SetWrapping(true, width - 60.0);

    return status;
  }

  public func Show(part: CName, value: String) {
    if !IsNameValid(part) {
      if this.root.IsVisible() { this.root.SetVisible(false); };
      return;
    };

    if NotEquals(part, this.part) {
      this.part = part;
      let completed = Equals(part, n"checkmark");
      this.icon.SetAtlasResource(completed ? r"base\\gameplay\\gui\\widgets\\hud_progress_bar\\twintone_logo_atlas.inkatlas" : r"base\\gameplay\\gui\\common\\icons\\atlas_common.inkatlas");
      this.icon.SetTexturePart(part);
      let color = completed ? n"MainColors.Blue" : n"MainColors.ActiveRed";
      DealerWidgets.Color(this.icon, color);
      DealerWidgets.Color(this.label, color);
    };

    if NotEquals(this.label.GetText(), value) { 
      this.label.SetText(value); 
    };

    if !this.root.IsVisible() { 
      this.root.SetVisible(true); 
    };
  }
}

