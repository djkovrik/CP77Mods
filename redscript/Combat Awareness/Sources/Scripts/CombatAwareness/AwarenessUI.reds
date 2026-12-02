module CombatAwareness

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
