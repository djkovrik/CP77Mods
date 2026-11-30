import Codeware.UI.*
import CarDealer.Classes.*
import CarDealer.Utils.*

public class CustomHubButton extends CustomButton {
  private let m_background: wref<inkRectangle>;
  private let m_mark: wref<inkRectangle>;
  private let m_rowActionOutline: wref<inkBorder>;
  private let m_icon: wref<inkImage>;
  private let m_selected: Bool;
  private let m_listRow: Bool;

  protected func CreateWidgets() -> Void {
    let root: ref<inkCanvas> = new inkCanvas();
    root.SetName(n"button");
    root.SetChildOrder(inkEChildOrder.Forward);
    root.SetSize(260.0, 66.0);
    root.SetInteractive(true);
    this.m_background = DealerWidgets.Fill(root, n"MainColors.MildBlue", 0.16);

    let mark: ref<inkRectangle> = new inkRectangle();
    mark.SetAnchor(inkEAnchor.LeftFillVerticaly);
    mark.SetWidth(5.0);
    DealerWidgets.Color(mark, n"MainColors.Blue");
    mark.Reparent(root, -1);
    this.m_mark = mark;

    let icon: ref<inkImage> = new inkImage();
    icon.SetSize(42.0, 42.0);
    icon.SetAtlasResource(r"base\\gameplay\\gui\\fullscreen\\hub_menu\\hub_atlas.inkatlas");
    icon.SetAnchor(inkEAnchor.CenterLeft);
    icon.SetAnchorPoint(0.0, 0.5);
    icon.SetVisible(false);
    icon.Reparent(root, -1);
    this.m_icon = icon;

    this.m_label = DealerWidgets.Text(root, "", 42, n"MainColors.White");
    DealerWidgets.Center(this.m_label);
    this.m_root = root;
    this.SetRootWidget(root);
  }

  protected func ApplyHoveredState() -> Void {
    let active = !this.m_isDisabled && this.m_isHovered;
    this.m_background.SetOpacity(active ? 0.63 : (this.m_selected ? 0.42 : (this.m_listRow ? 0.0 : 0.16)));
    this.m_mark.SetVisible(this.m_selected);
    if IsDefined(this.m_rowActionOutline) { 
      this.m_rowActionOutline.SetVisible(active); 
    };
  }

  protected func ApplyDisabledState() -> Void {
    this.m_root.SetOpacity(this.m_isDisabled ? 0.62 : 1.0);
    this.ApplyHoveredState();
  }

  protected cb func OnHoverOver(evt: ref<inkPointerEvent>) -> Bool {
    if !this.m_isHovered && !this.m_isDisabled && this.m_useSounds && !IsDefined(this.m_rowActionOutline) {
      this.PlaySound(n"Button", n"OnHover");
    };
    this.SetHoveredState(true);
  }

  public func PlaySound(widgetName: CName, eventName: CName, opt actionKey: CName) {
    let hover = Equals(eventName, n"OnHover");
    if Equals(widgetName, n"Button") && (hover || Equals(eventName, n"OnPress")) {
      DealerWidgets.PlayMenuSound(hover ? n"ui_menu_hover" : n"ui_menu_onpress");
    } else {
      super.PlaySound(widgetName, eventName, actionKey);
    };
  }

  public func ResetInteraction() {
    this.SetPressedState(false);
    this.SetHoveredState(false);
  }

  public func SetRowAction() {
    let outline = new DealerBorder();
    outline.SetAnchor(inkEAnchor.Fill);
    outline.SetThickness(2.0);
    outline.SetInteractive(false);
    
    DealerWidgets.Color(outline, n"MainColors.Blue");
    
    outline.SetVisible(false);
    outline.Reparent(this.m_root, -1);
    
    this.m_rowActionOutline = outline;
  }

  public func SetListRow() {
    this.m_listRow = true;
    this.ApplyHoveredState();
  }

  public func SetSoundOwner(owner: ref<inkGameController>) {
    this.SetGameController(owner);
  }

  public func Select(selected: Bool) {
    this.m_selected = selected;
    this.ApplyHoveredState();
  }

  public func SetTextColor(colorName: CName) { 
    DealerWidgets.Color(this.m_label, colorName); 
  }

  public func SetHoverColor(colorName: CName) { 
    DealerWidgets.Color(this.m_background, colorName); 
  }

  public func SetFluffColor(colorName: CName) { 
    DealerWidgets.Color(this.m_mark, colorName); 
  }

  public func SetLeftSideColor(colorName: CName) { 
    DealerWidgets.Color(this.m_mark, colorName); 
  }

  public func SetIcon(icon: CName) {
    this.m_icon.SetTexturePart(icon);
    this.m_icon.SetVisible(IsNameValid(icon));
  }

  public func SetIcon(icon: CName, atlas: ResRef) {
    this.m_icon.SetAtlasResource(atlas);
    this.SetIcon(icon);
  }

  public func SetArrow(previous: Bool) {
    this.SetIcon(previous ? n"arrow_left_bg" : n"arrow_right_bg", r"base\\gameplay\\gui\\common\\shapes\\atlas_shapes_sync.inkatlas");
    this.m_icon.SetSize(28.0, 27.0);
    DealerWidgets.Center(this.m_icon);
    DealerWidgets.Color(this.m_icon, n"MainColors.White");
  }

  public func SetHoveredState(hovered: Bool) { 
    super.SetHoveredState(hovered); 
  }

  public func SetDisabledState(disabled: Bool) { 
    super.SetDisabledState(disabled); 
  }

  public static func Create() -> ref<CustomHubButton> {
    let self: ref<CustomHubButton> = new CustomHubButton();
    self.CreateInstance();
    return self;
  }

  public static func Add(parent: ref<inkCompoundWidget>, name: CName, value: String, x: Float, y: Float, width: Float, height: Float, owner: ref<IScriptable>, callback: CName) -> ref<CustomHubButton> {
    let button: ref<CustomHubButton> = CustomHubButton.Create();
    button.SetName(name);
    button.SetText(value);
    button.SetPosition(x, y);
    button.GetRootWidget().SetSize(width, height);
    button.ToggleSounds(true);
    button.RegisterToCallback(n"OnBtnClick", owner, callback);
    button.Reparent(parent, owner as inkGameController);
    return button;
  }
}
