module CarDealer.Controllers
import CarDealer.Classes.*
import CarDealer.Utils.*


public class DealerImageController extends inkLogicController {
  private let image: wref<inkImage>;
  private let border: wref<inkBorder>;
  private let bounds: Vector2;
  private let atlas: ResRef;
  private let displayedAtlas: ResRef;
  private let part: CName;
  private let atlasToken: ref<ResourceToken>;
  private let bitmapToken: ref<ResourceToken>;
  private let uv: Vector2;

  public static func Create(parent: ref<inkCompoundWidget>, name: CName, x: Float, y: Float, width: Float, height: Float, opt framed: Bool) -> ref<DealerImageController> {
    let holder: ref<inkCanvas> = DealerWidgets.Canvas(parent, name, x, y, width, height);
    let controller: ref<DealerImageController> = new DealerImageController();
    controller.bounds = framed ? Vector2(width - 4.0, height - 4.0) : Vector2(width, height);
    controller.image = DealerWidgets.Image(holder, controller.bounds);
   
    if framed {
      let border: ref<DealerBorder> = new DealerBorder();
      DealerWidgets.Center(border);
      border.SetThickness(2.0);
      DealerWidgets.Color(border, n"MainColors.Grey");
      border.SetOpacity(0.65);
      border.SetVisible(false);
      border.Reparent(holder, -1);
      controller.border = border;
    };

    holder.AttachController(controller);

    return controller;
  }

  public func SetImage(atlas: ResRef, part: CName) {
    if Equals(this.atlas, atlas) && Equals(this.part, part) { 
      return; 
    };
    if NotEquals(this.atlas, atlas) { 
      this.atlasToken = null; 
    };

    this.atlas = atlas;
    this.part = part;
    this.bitmapToken = null;
    this.image.SetVisible(false);

    if IsDefined(this.border) { 
      this.border.SetVisible(false); 
    };

    if !ResRef.IsValid(atlas) || !IsNameValid(part) { 
      return; 
    };

    let requestAtlas = !IsDefined(this.atlasToken);
    if requestAtlas { 
      this.atlasToken = GameInstance.GetResourceDepot().LoadResource(atlas); 
    };

    if !IsDefined(this.atlasToken) || this.atlasToken.IsFailed() {
      this.ShowImage(this.bounds);
    } else {
      if this.atlasToken.IsLoaded() {
        this.OnAtlasReady(this.atlasToken);
      } else {
        if requestAtlas { 
          this.atlasToken.RegisterCallback(this, n"OnAtlasReady"); 
        };
      };
    };
  }

  private cb func OnAtlasReady(token: ref<ResourceToken>) {
    if !IsDefined(this.image) 
      || !IsDefined(token) 
      || !IsDefined(this.atlasToken) 
      || NotEquals(token.GetPath(), this.atlasToken.GetPath()) 
      || !IsNameValid(this.part) { 
        return; 
    };

    let data: ref<inkTextureAtlas> = token.GetResource() as inkTextureAtlas;
    if IsDefined(data) {
      if this.ReadPart(data.parts, ResourceAsyncRef.GetPath(data.texture)) { 
        return; 
      };

      let current: Int32 = EnumInt(data.textureResolution);
      let i: Int32 = 0;
      while i < 3 {
        let slot = (current + i) % 3;
        if this.ReadPart(data.slots[slot].parts, ResourceAsyncRef.GetPath(data.slots[slot].texture)) { 
          return; 
        };
        i += 1;
      };
    };

    this.ShowImage(this.bounds);
  }

  private func ReadPart(const parts: script_ref<array<inkTextureAtlasMapper>>, texture: ResRef) -> Bool {
    let i: Int32 = 0;

    while i < ArraySize(Deref(parts)) {
      if Equals(Deref(parts)[i].partName, this.part) {
        let pixels = Deref(parts)[i].clippingRectInPixels;
        if pixels.right > pixels.left && pixels.bottom > pixels.top {
          this.Fit(Cast<Float>(pixels.right - pixels.left), Cast<Float>(pixels.bottom - pixels.top));
          return true;
        };

        if !ResRef.IsValid(texture) { 
          return false; 
        };

        let rect = Deref(parts)[i].clippingRectInUVCoords;
        this.uv = Vector2(AbsF(rect.Right - rect.Left), AbsF(rect.Bottom - rect.Top));
        
        if this.uv.X <= 0.0 || this.uv.Y <= 0.0 { 
          return false; 
        };
        
        this.bitmapToken = GameInstance.GetResourceDepot().LoadResource(texture);
        
        if !IsDefined(this.bitmapToken) || this.bitmapToken.IsFailed() { 
          return false; 
        };

        if this.bitmapToken.IsLoaded() {
          this.OnBitmapReady(this.bitmapToken);
        } else {
          this.bitmapToken.RegisterCallback(this, n"OnBitmapReady");
        };

        return true;
      };

      i += 1;
    };

    return false;
  }

  private cb func OnBitmapReady(token: ref<ResourceToken>) {
    if !IsDefined(this.image) 
      || !IsDefined(token) 
      || !IsDefined(this.bitmapToken) 
      || NotEquals(token.GetPath(), this.bitmapToken.GetPath()) { 
        return; 
    };

    let bitmap: ref<CBitmapTexture> = token.GetResource() as CBitmapTexture;
   
    if IsDefined(bitmap) {
      this.Fit(Cast<Float>(RoundF(this.uv.X * Cast<Float>(bitmap.width))), Cast<Float>(RoundF(this.uv.Y * Cast<Float>(bitmap.height))));
    } else {
      this.ShowImage(this.bounds);
    };
  }

  private func Fit(width: Float, height: Float) {
    if width > 0.0 && height > 0.0 {
      let scale: Float = MinF(this.bounds.X / width, this.bounds.Y / height);
      this.ShowImage(Vector2(width * scale, height * scale));
    } else {
      this.ShowImage(this.bounds);
    };
  }

  private func ShowImage(size: Vector2) {
    let replaceImage: Bool = IsDefined(this.border) && NotEquals(this.displayedAtlas, this.atlas);
    let image: ref<inkImage> = this.image;
    if replaceImage {
      image = new inkImage();
      DealerWidgets.Center(image);
      image.SetFitToContent(false);
      image.SetContentHAlign(inkEHorizontalAlign.Fill);
      image.SetContentVAlign(inkEVerticalAlign.Fill);
    };

    image.SetSize(size);
    image.SetAtlasResource(this.atlas);
    image.SetTexturePart(this.part);
    if replaceImage {
      let holder: ref<inkCompoundWidget> = this.GetRootCompoundWidget();
      image.Reparent(holder, 0);
      holder.RemoveChild(this.image);
      this.image = image;
      this.displayedAtlas = this.atlas;
    };
    image.SetVisible(true);
    
    if IsDefined(this.border) {
      this.border.SetSize(size.X + 4.0, size.Y + 4.0);
      this.border.SetVisible(true);
    };
  }
}

public class DealerNameController extends inkLogicController {
  private let label: wref<inkText>;
  private let sample: wref<inkText>;
  private let reveal: wref<inkWidget>;
  private let value: String;
  private let fullWidth: Float;
  private let shortWidth: Float;
  private let twoLineHeight: Float;
  private let length: Int32;
  private let low: Int32;
  private let high: Int32;
  private let trial: Int32;
  private let measuring: Bool;

  public static func Create(parent: ref<inkCompoundWidget>, x: Float, y: Float, width: Float, height: Float, size: Int32, opt reveal: ref<inkWidget>, opt shortWidth: Float) -> ref<DealerNameController> {
    let holder: ref<inkCanvas> = DealerWidgets.Canvas(parent, n"VehicleName", x, y, width, height);
    let label: ref<inkText> = DealerWidgets.Text(holder, "", size, n"MainColors.White");

    label.SetAnchor(inkEAnchor.CenterLeft);
    label.SetAnchorPoint(0.0, 0.5);
    label.SetFitToContent(false);
    label.SetSize(width, height);
    label.SetVerticalAlignment(textVerticalAlignment.Center);
    label.SetOverflowPolicy(textOverflowPolicy.DotsEndLastLine);
    label.SetWrapping(true, width, textWrappingPolicy.Default);
    
    let sample: ref<inkText> = DealerWidgets.Text(holder, "M\nM", size, n"MainColors.White");
    sample.SetVisible(false);
    sample.SetAffectsLayoutWhenHidden(true);

    let controller: ref<DealerNameController> = new DealerNameController();
    controller.label = label;
    controller.sample = sample;
    controller.reveal = reveal;
    controller.fullWidth = width;
    controller.shortWidth = shortWidth;
    holder.AttachController(controller);

    return controller;
  }

  public func SetNameText(value: String) {
    if this.length > 0 && Equals(value, this.value) { 
      return; 
    };

    this.value = value;
    this.length = UTF8StrLen(value);
    this.trial = this.length;
    this.low = 0;
    this.high = this.length;
    this.measuring = true;
    this.label.SetWidth(this.fullWidth);
    this.label.SetWrapping(true, this.fullWidth);
    this.label.SetText(value);
    this.sample.SetWrapping(true, this.fullWidth);
    
    if this.twoLineHeight > 0.0 { 
      this.sample.SetText(value); 
    };

    if IsDefined(this.reveal) {
      this.reveal.SetVisible(false);
    };
  }

  private func Shortened(keep: Int32) -> String {
    let tail = keep / 2;
    let prefix = UTF8StrLeft(this.value, keep - tail);
    let suffix = UTF8StrRight(this.value, tail);
    let firstBreak = StrFindLast(prefix, " ");
    let lastBreak = StrFindFirst(suffix, " ");
    
    if firstBreak > 0 && NotEquals(UTF8StrMid(this.value, keep - tail, 1), " ") {
      prefix = StrLeft(prefix, firstBreak);
    };

    if lastBreak >= 0 && lastBreak < StrLen(suffix) - 1 && NotEquals(UTF8StrMid(this.value, this.length - tail - 1, 1), " ") {
      suffix = StrRight(suffix, StrLen(suffix) - lastBreak - 1);
    };

    return prefix + "…" + suffix;
  }

  protected cb func OnArrangeChildrenComplete() -> Bool {
    if !this.measuring { 
      return false; 
    };

    let size = this.sample.GetDesiredSize();
    if size.Y <= 0.0 { 
      return false; 
    };

    if this.twoLineHeight <= 0.0 {
      this.twoLineHeight = size.Y;
      this.sample.SetText(this.value);
      return true;
    };

    let wrapping = this.sample.GetWrapping();
    let fits = size.Y <= this.twoLineHeight + 1.0 && size.X <= wrapping.wrappingAtPosition + 1.0;
    
    if this.trial == this.length && fits {
      this.measuring = false;
      return true;
    };

    if IsDefined(this.reveal) && !this.reveal.IsVisible() {
      this.reveal.SetVisible(true);
      this.label.SetWidth(this.shortWidth);
      this.label.SetWrapping(true, this.shortWidth);
      this.sample.SetWrapping(true, this.shortWidth);
    };

    let current = this.sample.GetText();
    let candidate: String;
    
    while this.measuring {
      if fits {
        this.low = this.trial;
      } else {
        this.high = Max(0, this.trial - 1);
      };
      if this.low >= this.high {
        this.measuring = false;
        this.label.SetText(this.Shortened(this.low));
      } else {
        this.trial = (this.low + this.high + 1) / 2;
        candidate = this.Shortened(this.trial);
        if NotEquals(candidate, current) {
          this.sample.SetText(candidate);
          return true;
        };
      };
    };
  }
}
