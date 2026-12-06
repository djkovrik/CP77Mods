module CarDealer.Content
import CarDealer.System.PurchasableVehicleSystem
import CarDealer.Transactions.VehicleTradeResult
import CarDealer.Classes.*
import CarDealer.Controllers.*
import CarDealer.Utils.*

public class CarDealerContentController extends inkGameController {
  private let playerPuppet: wref<PlayerPuppet>;
  private let purchaseSystem: ref<PurchasableVehicleSystem>;
  private let vehiclesStock: array<ref<PurchasableVehicleBundle>>;
  private let vehicleIndex: Int32;
  private let vehicleVariantIndex: Int32;
  private let page: wref<inkCanvas>;
  private let restoreScroll: Bool;
  private let lots: wref<inkCanvas>;
  private let lotNavigation: wref<inkCanvas>;
  private let searchButton: wref<CustomHubButton>;
  private let searchGlyph: wref<inkCanvas>;
  private let searchEditor: wref<inkCanvas>;
  private let searchInput: wref<inkTextInput>;
  private let searchComputer: wref<Computer>;
  private let searchPlaceholder: wref<inkText>;
  private let searchHint: wref<inkCanvas>;
  private let noMatches: wref<inkText>;
  private let searchNames: array<String>;
  private let searchQuery: String;
  private let searching: Bool;
  private let editingSearch: Bool;
  private let returnLot: Int32;
  private let returnVariant: Int32;
  private let returnPosition: Float;
  private let pickedResult: Bool;
  private let revealLot: Bool;
  private let lotNumber: wref<inkText>;
  private let wallet: wref<inkText>;
  private let catalogTab: wref<CustomHubButton>;
  private let sellTab: wref<CustomHubButton>;
  private let catalog: wref<inkCanvas>;
  private let garage: wref<inkCanvas>;
  private let sponsor: wref<inkHorizontalPanel>;
  private let selling: Bool;
  private let rows: array<wref<CustomHubButton>>;
  private let listScroll: ref<inkScrollController>;
  private let listPosition: Float;
  private let detail: wref<inkCanvas>;
  private let title: wref<DealerNameController>;
  private let preview: wref<DealerImageController>;
  private let version: wref<inkCanvas>;
  private let versionNumber: wref<inkText>;
  private let credLabel: wref<inkText>;
  private let priceLabel: wref<inkText>;
  private let status: ref<DealerStatus>;
  private let buy: wref<CustomHubButton>;
  private let fullNamePanel: wref<inkCanvas>;
  private let returnTarget: wref<inkWidget>;

  protected cb func OnInitialize() -> Bool {
    this.playerPuppet = GameInstance.GetPlayerSystem(GetGameInstance()).GetLocalPlayerControlledGameObject() as PlayerPuppet;
    this.purchaseSystem = PurchasableVehicleSystem.GetInstance(GetGameInstance());
    this.vehiclesStock = this.purchaseSystem.m_storeVehicles;
    this.vehicleIndex = 0;
    this.vehicleVariantIndex = 0;
    this.listPosition = 0.0;
    this.restoreScroll = false;
    this.revealLot = false;
    this.searchQuery = "";

    let root = this.GetRootCompoundWidget();
    root.RemoveAllChildren();

    let viewport: ref<inkCanvas> = new inkCanvas();
    viewport.SetName(n"SiteViewport");
    viewport.SetAnchor(inkEAnchor.Fill);
    viewport.SetChildOrder(inkEChildOrder.Forward);
    viewport.Reparent(root);

    let content = new inkCanvas();
    content.SetName(n"SiteContent");
    content.SetAnchor(inkEAnchor.Fill);
    content.Reparent(viewport);
    this.page = DealerWidgets.Canvas(content, n"Dealer", 0.0, 0.0, 2560.0, 1000.0);
    this.page.SetOpacity(0.0);
   
    DealerWidgets.Center(this.page);
    
    this.page.SetInteractive(true);
    this.page.SetRenderTransformPivot(Vector2(0.5, 0.5));
    this.CreateHeader();
    this.catalog = DealerWidgets.Canvas(this.page, n"Catalog", 0.0, 116.0, 2560.0, 884.0);
    this.garage = DealerWidgets.Canvas(this.page, n"Garage", 0.0, 116.0, 2560.0, 884.0);
    
    if ArraySize(this.vehiclesStock) > 0 {
      this.CreateDealerList();
      this.CreateDealerCard();
      this.CreateSearchHint();
    };

    this.OpenCatalog();
    
    let layout: ref<DealerPageLayout> = new DealerPageLayout();
    layout.content = content;
    layout.page = this.page;
    viewport.AttachController(layout);
  }

  protected cb func OnArrangeChildrenComplete() -> Bool {
    if this.selling || !IsDefined(this.listScroll) {
      return false;
    };
    if this.revealLot {
      this.revealLot = false;
      this.listScroll.EnsureVisible(this.rows[this.vehicleIndex].GetRootWidget());
    } else if this.restoreScroll {
      this.restoreScroll = false;
      this.listScroll.SetScrollPosition(this.listPosition);
    };
  }

  protected cb func OnUninitialize() -> Bool {
    this.CloseFullName(false);
    if this.searching {
      this.EndSearchInput();
    };
    this.listScroll = null;
    ArrayClear(this.rows);
    ArrayClear(this.searchNames);
  }

  private func Button(parent: ref<inkCompoundWidget>, name: CName, text: String, x: Float, y: Float, width: Float, height: Float) -> ref<CustomHubButton> {
    return CustomHubButton.Add(parent, name, text, x, y, width, height, this, n"OnDealerButtonClick");
  }

  private func Rule(parent: ref<inkCompoundWidget>, x: Float, y: Float, width: Float, height: Float) {
    let line = DealerWidgets.Canvas(parent, n"Rule", x, y, width, height);
    DealerWidgets.Fill(line, n"MainColors.Grey", 0.55);
  }

  private func CreateHeader() {
    let header: ref<inkCanvas> = DealerWidgets.Canvas(this.page, n"Header", 0.0, 0.0, 2560.0, 114.0);
    this.lots = DealerWidgets.Canvas(header, n"Lots", 28.0, 0.0, 682.0, 114.0);
    
    this.lotNavigation = DealerWidgets.Canvas(this.lots, n"LotNavigation", 0.0, 0.0, 600.0, 114.0);
    let label: ref<inkText> = DealerWidgets.Text(this.lotNavigation, GetLocalizedTextByKey(n"Mod-Car-Dealer-Lots"), 46, n"MainColors.White");
    label.SetMargin(20.0, 23.0, 0.0, 0.0);
    
    let count = ArraySize(this.vehiclesStock);
    
    if count > 1 {
      this.Button(this.lotNavigation, n"PrevLot", "", 180.0, 22.0, 76.0, 68.0).SetArrow(true);
      this.Button(this.lotNavigation, n"NextLot", "", 476.0, 22.0, 76.0, 68.0).SetArrow(false);
    };

    let counter: ref<inkCanvas> = DealerWidgets.Canvas(this.lotNavigation, n"Counter", 260.0, 12.0, 212.0, 86.0);
    this.lotNumber = DealerWidgets.Text(counter, "", 43, n"MainColors.White");
    DealerWidgets.Center(this.lotNumber);
    if count > 0 {
      this.CreateSearchControls();
    };
    this.Rule(this.lots, 698.0, 17.0, 2.0, 78.0);
    this.catalogTab = this.Button(header, n"Catalog", GetLocalizedTextByKey(n"Mod-Car-Dealer-Catalog"), 772.0, 18.0, 270.0, 76.0);
    
    if this.ShouldShowSellButton() {
      this.sellTab = this.Button(header, n"Sell", GetLocalizedText("LocKey#6760"), 1046.0, 18.0, 258.0, 76.0);
    };

    let funds: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    funds.SetFitToContent(true);
    funds.SetAnchor(inkEAnchor.CenterRight);
    funds.SetAnchorPoint(1.0, 0.5);
    funds.SetMargin(0.0, 0.0, 48.0, 0.0);
    funds.Reparent(header);
    
    DealerWidgets.Text(funds, GetLocalizedTextByKey(n"Mod-Car-Dealer-Wallet"), 44, n"MainColors.White", n"Regular");
    
    this.wallet = DealerWidgets.Text(funds, "", 48, n"MainColors.Gold");
    this.wallet.SetMargin(30.0, 0.0, 0.0, 0.0);
    this.Rule(header, 0.0, 112.0, 2560.0, 2.0);
  }

  private func CreateSearchControls() {
    this.searchButton = this.Button(this.lots, n"SearchLots", "", 606.0, 22.0, 76.0, 68.0);
    
    let button = this.searchButton.GetRootCompoundWidget();
    this.searchGlyph = DealerWidgets.Canvas(button, n"Magnifier", 0.0, 0.0, 76.0, 68.0);
    
    let handle: ref<inkRectangle> = new inkRectangle();
    handle.SetSize(5.0, 19.0);
    handle.SetMargin(45.0, 37.0, 0.0, 0.0);
    handle.SetRenderTransformPivot(0.5, 0.0);
    handle.SetRotation(-45.0);
    DealerWidgets.Color(handle, n"MainColors.White");
    handle.Reparent(this.searchGlyph);
    
    let rim: ref<inkCircle> = new inkCircle();
    rim.SetSegmentsNumber(32u);
    rim.SetSize(30.0, 30.0);
    rim.SetMargin(18.0, 13.0, 0.0, 0.0);
    DealerWidgets.Color(rim, n"MainColors.White");
    rim.Reparent(this.searchGlyph);
    
    let lens: ref<inkCircle> = new inkCircle();
    lens.SetSegmentsNumber(32u);
    lens.SetSize(21.0, 21.0);
    lens.SetMargin(22.5, 17.5, 0.0, 0.0);
    DealerWidgets.Color(lens, n"MainColors.Black");
    lens.Reparent(this.searchGlyph);
    button.RegisterToCallback(n"OnEnter", this, n"OnSearchHover");
    button.RegisterToCallback(n"OnLeave", this, n"OnSearchLeave");

    let field = DealerWidgets.Canvas(this.lots, n"SearchField", 0.0, 22.0, 586.0, 68.0);
    field.SetInteractive(true);
    field.RegisterToCallback(n"OnRelease", this, n"OnSearchFieldClick");
    
    this.searchEditor = field;
    DealerWidgets.Fill(field, n"MainColors.Black", 0.70);
    
    let border = new DealerBorder();
    border.SetAnchor(inkEAnchor.Fill);
    border.SetThickness(2.0);
    DealerWidgets.Color(border, n"MainColors.Blue");
    border.Reparent(field);

    let prompt: String = GetLocalizedTextByKey(n"Mod-Car-Dealer-Search");
    let textMargin = inkMargin(20.0, 6.0, 0.0, 0.0);
    this.searchPlaceholder = DealerWidgets.Text(field, prompt, 40, n"MainColors.White", n"Regular");
    this.searchPlaceholder.SetMargin(textMargin);
    this.searchPlaceholder.SetVerticalAlignment(textVerticalAlignment.Top);
    this.searchPlaceholder.SetOpacity(0.60);
    
    let input: ref<inkTextInput> = new inkTextInput();
    input.SetName(n"SearchInput");
    input.SetMargin(textMargin);
    input.SetSize(550.0, field.GetHeight() - textMargin.top);
    input.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
    input.SetFontStyle(n"Regular");
    input.SetFontSize(40);
    input.SetVerticalAlignment(textVerticalAlignment.Top);
    input.SetLetterCase(textLetterCase.OriginalCase);
    input.SetMaxChars(128u);
    input.SetInteractive(false);
    input.SetSupportFocus(true);
    
    DealerWidgets.Color(input, n"MainColors.White");
    
    input.Reparent(field);
    input.RegisterToCallback(n"OnTextChanged", this, n"OnSearchTextChanged");
    input.RegisterToCallback(n"OnInputKey", this, n"OnSearchKey");
    input.RegisterToCallback(n"OnFocusLost", this, n"OnSearchFocusLost");
    
    this.searchInput = input;
    this.searchEditor.SetVisible(false);
  }

  private func CreateSearchHint() {
    this.searchHint = DealerWidgets.Canvas(this.page, n"SearchHint", 270.0, 97.0, 440.0, 62.0);
    DealerWidgets.Fill(this.searchHint, n"MainColors.Black", 0.95);
    
    let label = DealerWidgets.Text(this.searchHint, GetLocalizedTextByKey(n"Mod-Car-Dealer-Search"), 36, n"MainColors.White");
    DealerWidgets.Center(label);
    
    this.searchHint.SetVisible(false);
  }

  protected cb func OnSearchHover(evt: ref<inkPointerEvent>) -> Bool {
    this.searchHint.SetVisible(!this.searching && !this.selling && !IsDefined(this.fullNamePanel));
  }

  protected cb func OnSearchLeave(evt: ref<inkPointerEvent>) -> Bool {
    this.searchHint.SetVisible(false);
  }

  private func OpenSearch() {
    if this.searching || this.selling || ArraySize(this.rows) == 0 {
      return;
    };

    this.listScroll.UpdateScrollPositionFromScrollArea();
    this.returnPosition = this.listScroll.GetScrollPosition();
    this.returnLot = this.vehicleIndex;
    this.returnVariant = this.vehicleVariantIndex;
    this.pickedResult = false;
    this.restoreScroll = false;
    this.revealLot = false;
    this.searchHint.SetVisible(false);
    this.searchGlyph.SetVisible(false);
    this.searchButton.SetText("×");
    this.lotNavigation.SetVisible(false);
    this.searchEditor.SetVisible(true);
    this.searching = true;
    this.searchComputer = this.GetOwnerEntity() as Computer;
    
    if IsDefined(this.searchComputer) {
      this.searchComputer.dealerSearchOwner = this;
    };

    this.searchInput.SetText("");
    this.searchPlaceholder.SetVisible(true);
    this.RegisterToGlobalInputCallback(n"OnPreOnPress", this, n"OnSearchActionPress");
    this.RegisterToGlobalInputCallback(n"OnPreOnRelease", this, n"OnSearchActionRelease");
    
    this.FocusSearch();
  }

  private func FocusSearch() {
    this.editingSearch = true;
    this.searchInput.SetInteractive(true);
    this.RequestSetFocus(this.searchInput);
    this.searchInput.RequestFocus();
  }

  private func BlurSearch() {
    if this.editingSearch {
      this.editingSearch = false;
      this.searchInput.RequestUnfocus();
      this.RequestSetFocus(null);
      this.searchInput.SetInteractive(false);
    };
  }

  protected cb func OnSearchFieldClick(evt: ref<inkPointerEvent>) -> Bool {
    if this.searching && !this.editingSearch && !IsDefined(this.fullNamePanel) &&
       (evt.IsAction(n"click") || evt.IsAction(n"click_devices") || evt.IsAction(n"tap") || evt.IsAction(n"mouse_left")) {
      this.FocusSearch();
    };
  }

  protected cb func OnSearchFocusLost(evt: ref<inkEvent>) -> Bool {
    this.editingSearch = false;
    this.searchInput.SetInteractive(false);
  }

  protected cb func OnSearchKey(evt: ref<inkKeyInputEvent>) -> Bool {
    if this.searching && Equals(evt.GetKey(), EInputKey.IK_Enter) {
      evt.Handle();
      evt.Consume();
      if Equals(evt.GetAction(), EInputAction.IACT_Release) {
        this.BlurSearch();
      };
    };
  }

  protected cb func OnSearchActionPress(evt: ref<inkPointerEvent>) -> Bool {
    if evt.IsAction(n"click") && IsDefined(evt.GetTarget()) && !this.IsWithinWidget(evt.GetTarget(), this.page) {
      this.CloseFullName(false);
      this.CloseSearch(false);
      return false;
    };
    if this.IsSearchBackAction(evt) {
      if !this.IsSearchPageVisible() {
        this.CloseSearch(false);
        return false;
      };
      evt.Handle();
      evt.Consume();
    } else if this.editingSearch 
      && evt.IsAction(n"mouse_left") 
      && !this.IsWithinWidget(evt.GetTarget(), this.searchEditor) {
        this.BlurSearch();
    };
  }

  private func IsSearchBackAction(evt: ref<inkPointerEvent>) -> Bool {
    return evt.IsAction(n"back") || evt.IsAction(n"cancel") || evt.IsAction(n"UI_Cancel") || evt.IsAction(n"UI_Exit");
  }

  private func IsWithinWidget(widget: wref<inkWidget>, parent: wref<inkWidget>) -> Bool {
    while IsDefined(widget) {
      if Equals(widget, parent) {
        return true;
      };
      widget = widget.GetParentWidget();
    };
    return false;
  }

  public func IsSearchPageVisible() -> Bool {
    let widget: wref<inkWidget> = this.searchEditor;
    while IsDefined(widget) {
      if !widget.IsVisible() {
        return false;
      };
      widget = widget.GetParentWidget();
    };
    return this.searching;
  }

  protected cb func OnSearchActionRelease(evt: ref<inkPointerEvent>) -> Bool {
    if this.IsSearchBackAction(evt) {
      evt.Handle();
      evt.Consume();

      if evt.IsAction(n"back") {
        if IsDefined(this.fullNamePanel) {
          this.CloseFullName(true);
        } else {
          this.CloseSearch(true);
        };
      };
    };
  }

  protected cb func OnSearchTextChanged(value: String) -> Bool {
    if !this.searching || IsDefined(this.fullNamePanel) {
      return false;
    };

    let query = UTF8StrLower(this.searchInput.GetText());
    this.searchPlaceholder.SetVisible(Equals(query, ""));
    if Equals(query, this.searchQuery) {
      return false;
    };

    this.searchQuery = query;
    let first: Int32 = -1;
    let keepSelection: Bool;
    let i: Int32 = 0;
    let all = Equals(query, "");
    for name in this.searchNames {
      let show = all || StrContains(name, query);
      let row = this.rows[i].GetRootWidget();
      if NotEquals(row.IsVisible(), show) {
        row.SetVisible(show);
      };
      if show {
        if first < 0 { first = i; };
        if i == this.vehicleIndex { keepSelection = true; };
      };
      i += 1;
    };

    this.noMatches.SetVisible(first < 0);
    this.detail.SetVisible(first >= 0);
    this.revealLot = first >= 0;

    if first >= 0 && !keepSelection {
      this.SelectLot(first);
    };
  }

  private func RememberSearchChoice() {
    this.returnLot = this.vehicleIndex;
    this.returnVariant = this.vehicleVariantIndex;
    this.pickedResult = true;
  }

  private func EndSearchInput() {
    this.searching = false;
    if IsDefined(this.searchComputer) && IsDefined(this.searchComputer.dealerSearchOwner) &&
       Equals(this.searchComputer.dealerSearchOwner.GetRootWidget(), this.GetRootWidget()) {
      this.searchComputer.dealerSearchOwner = null;
    };

    this.searchComputer = null;
    this.BlurSearch();
    this.UnregisterFromGlobalInputCallback(n"OnPreOnPress", this, n"OnSearchActionPress");
    this.UnregisterFromGlobalInputCallback(n"OnPreOnRelease", this, n"OnSearchActionRelease");
  }

  private func CloseSearch(restoreCursor: Bool) {
    if !this.searching {
      return;
    };
    this.EndSearchInput();
    if NotEquals(this.searchQuery, "") {
      for row in this.rows {
        row.GetRootWidget().SetVisible(true);
      };
    };

    this.searchQuery = "";
    this.searchEditor.SetVisible(false);
    this.searchButton.SetText("");
    this.searchGlyph.SetVisible(true);
    this.lotNavigation.SetVisible(true);
    this.noMatches.SetVisible(false);
    this.detail.SetVisible(true);
    this.rows[this.vehicleIndex].Select(false);
    this.vehicleIndex = this.returnLot;
    this.vehicleVariantIndex = this.returnVariant;
    this.rows[this.vehicleIndex].Select(true);
    this.ShowDealerCurrentPage();
    this.listPosition = this.returnPosition;
    this.restoreScroll = !this.pickedResult;
    this.revealLot = this.pickedResult;
    
    if restoreCursor {
      if this.searchButton.IsHovered() {
        this.searchHint.SetVisible(true);
      } else {
        this.SetCursorOverWidget(this.searchButton.GetRootWidget());
      };
    };
  }

  private func CreateDealerList() {
    let list: ref<inkCanvas> = DealerWidgets.Canvas(this.catalog, n"LotList", 20.0, 12.0, 688.0, 854.0);
    list.SetInteractive(true);
    
    let body: ref<inkVerticalPanel>;
    this.listScroll = DealerWidgets.Scroll(list, body);
    
    let i: Int32 = 0;
    for bundle in this.vehiclesStock {
      let row = CustomHubButton.Add(body, StringToName(ToString(i)), "", 0.0, 0.0, 672.0, 120.0, this, n"OnLotClick");
      row.SetListRow();
      let root = row.GetRootCompoundWidget();
      let title = DealerNameController.Create(root, 36.0, 0.0, 612.0, 118.0, 42);
      let name = GetLocalizedTextByKey(bundle.variants[0].record.DisplayName());
      title.SetNameText(name);
      ArrayPush(this.searchNames, UTF8StrLower(name));
      root.SetAffectsLayoutWhenHidden(false);
      this.Rule(root, 0.0, 118.0, 672.0, 2.0);
      ArrayPush(this.rows, row);
      i += 1;
    };

    this.noMatches = DealerWidgets.Text(this.catalog, GetLocalizedTextByKey(n"Mod-Car-Dealer-NoMatches"), 40, n"MainColors.White", n"Regular");
    this.noMatches.SetMargin(54.0, 34.0, 0.0, 0.0);
    this.noMatches.SetWrapping(true, 628.0);
    this.noMatches.SetVisible(false);
    this.Rule(this.catalog, 726.0, 0.0, 2.0, 884.0);
  }

  private func CreateDealerCard() {
    this.detail = DealerWidgets.Canvas(this.catalog, n"VehicleCard", 752.0, 12.0, 1776.0, 854.0);
    
    let showName = this.Button(this.detail, n"FullName", GetLocalizedTextByKey(n"Mod-Car-Dealer-FullName"), 1396.0, 24.0, 380.0, 68.0);
    showName.GetRootWidget().SetVisible(false);
    
    this.title = DealerNameController.Create(this.detail, 0.0, 0.0, 1770.0, 140.0, 60, showName.GetRootWidget(), 1384.0);
    this.preview = DealerImageController.Create(this.detail, n"Preview", 0.0, 148.0, 1776.0, 578.0, true);
    this.Rule(this.detail, 0.0, 742.0, 1776.0, 2.0);
    this.Rule(this.detail, 0.0, 852.0, 1776.0, 2.0);
    this.version = DealerWidgets.Canvas(this.detail, n"Version", 0.0, 754.0, 426.0, 90.0);
    
    let label = DealerWidgets.Text(this.version, GetLocalizedTextByKey(n"Mod-Car-Dealer-Version"), 34, n"MainColors.White", n"Regular");
    label.SetSize(172.0, 88.0);
    label.SetFitToContent(false);
    label.SetVerticalAlignment(textVerticalAlignment.Center);
    label.SetWrapping(true, 172.0);
    this.Button(this.version, n"PrevVersion", "", 178.0, 11.0, 68.0, 64.0).SetArrow(true);
    
    let count: ref<inkCanvas> = DealerWidgets.Canvas(this.version, n"Counter", 248.0, 0.0, 106.0, 86.0);
    this.versionNumber = DealerWidgets.Text(count, "", 38, n"MainColors.White");
    DealerWidgets.Center(this.versionNumber);
   
    this.Button(this.version, n"NextVersion", "", 356.0, 11.0, 68.0, 64.0).SetArrow(false);
    
    this.credLabel = DealerWidgets.Text(this.detail, "", 36, n"MainColors.White", n"Regular");
    this.credLabel.SetFitToContent(false);
    this.credLabel.SetSize(296.0, 104.0);
    this.credLabel.SetWrapping(true, 296.0);
    this.credLabel.SetVerticalAlignment(textVerticalAlignment.Center);
    this.priceLabel = DealerWidgets.Text(this.detail, "", 46, n"MainColors.Gold");
    this.priceLabel.SetFitToContent(false);
    this.priceLabel.SetSize(378.0, 104.0);
    this.priceLabel.SetMargin(758.0, 746.0, 0.0, 0.0);
    this.priceLabel.SetHorizontalAlignment(textHorizontalAlignment.Right);
    this.priceLabel.SetVerticalAlignment(textVerticalAlignment.Center);
    this.buy = this.Button(this.detail, n"Buy", DealerTexts.Buy(), 1160.0, 758.0, 608.0, 80.0);
    
    let outline = new DealerBorder();
    outline.SetAnchor(inkEAnchor.Fill);
    outline.SetThickness(2.0);
    DealerWidgets.Color(outline, n"MainColors.MildBlue");
    outline.SetOpacity(0.85);
    outline.Reparent(this.buy.GetRootCompoundWidget());
   
    this.status = DealerStatus.Create(this.detail, 1160.0, 744.0, 612.0, 108.0, 34);
  }

  private func ReadBalance() -> Int32 {
    return GameInstance.GetTransactionSystem(GetGameInstance()).GetItemQuantity(this.playerPuppet, MarketSystem.Money());
  }

  public func RefreshBalance() {
    this.wallet.SetText(DealerWidgets.Money(this.ReadBalance()));
  }

  public func ShowDealerCurrentPage() {
    if ArraySize(this.vehiclesStock) == 0 { 
      return; 
    };

    let bundle = this.vehiclesStock[this.vehicleIndex];
    let variant = bundle.variants[this.vehicleVariantIndex];
    let variants = ArraySize(bundle.variants);
    
    this.lotNumber.SetText(s"\(this.vehicleIndex + 1) / \(ArraySize(this.vehiclesStock))");
    this.title.SetNameText(GetLocalizedTextByKey(variant.record.DisplayName()));
    this.preview.SetImage(variant.dealerAtlasPath, variant.dealerPartName);
    this.version.SetVisible(variants > 1);
    this.versionNumber.SetText(s"\(this.vehicleVariantIndex + 1) / \(variants)");
    this.credLabel.SetMargin(variants > 1 ? 456.0 : 12.0, 746.0, 0.0, 0.0);
    this.credLabel.SetText(StrReplace(GetLocalizedTextByKey(n"Mod-Car-Dealer-Required-Cred"), "{cred}", ToString(bundle.cred)));
    this.priceLabel.SetText(DealerWidgets.Money(bundle.price));
    this.RefreshDealerControls(variant.record.GetID(), bundle.cred, bundle.price);
  }

  public func RefreshDealerControls(id: TweakDBID, cred: Int32, price: Int32) {
    let balance = this.ReadBalance();
    let playerCred = Cast<Int32>(GameInstance.GetStatsSystem(GetGameInstance()).GetStatValue(Cast<StatsObjectID>(this.playerPuppet.GetEntityID()), gamedataStatType.StreetCred));
    let state = this.purchaseSystem.GetTradeState(id);
    let reason: String;
    let icon: CName;
    
    if Equals(state, VehicleTradeResult.CompensationPending) {
      icon = n"ico_exclamation_circle";
      reason = DealerTexts.PendingStatus();
    } else {
      if Equals(state, VehicleTradeResult.ReviewRequired) {
        icon = n"ico_exclamation_circle";
        reason = DealerTexts.ReviewStatus();
      } else {
        if this.purchaseSystem.IsPurchased(id) {
          icon = n"checkmark";
          reason = GetLocalizedTextByKey(n"Mod-Car-Dealer-Owned");
        } else {
          if playerCred < cred {
            icon = n"ico_lock";
            reason = s"\(DealerTexts.NoCred())\n\(playerCred) / \(cred) SC";
          } else {
            if balance < price {
              let missing = StrReplace(GetLocalizedTextByKey(n"Mod-Car-Dealer-Missing"), "{amount}", DealerWidgets.Money(price - balance));
              icon = n"ico_lock";
              reason = s"\(DealerTexts.NoMoni())\n\(missing)";
            };
          };
        };
      };
    };

    let blocked: Bool = IsNameValid(icon);
    this.status.Show(icon, reason);
    this.buy.SetDisabled(blocked);
    this.buy.GetRootWidget().SetVisible(!blocked);
    this.wallet.SetText(DealerWidgets.Money(balance));
  }

  protected cb func OnLotClick(widget: wref<inkWidget>) -> Bool {
    if !this.selling && !IsDefined(this.fullNamePanel) {
      let index = StringToInt(NameToString(widget.GetName()));
      if !widget.IsVisible() {
        return false;
      };
      this.SelectLot(index);
      if this.searching {
        this.BlurSearch();
        this.RememberSearchChoice();
      };
    };
  }

  private func SelectLot(index: Int32) {
    if index == this.vehicleIndex { 
      return;
    };
    
    this.rows[this.vehicleIndex].Select(false);
    this.vehicleIndex = index;
    this.vehicleVariantIndex = 0;
    this.rows[index].Select(true);
    if !this.revealLot {
      this.listScroll.EnsureVisible(this.rows[index].GetRootWidget());
    };
    this.ShowDealerCurrentPage();
  }

  protected cb func OnDealerButtonClick(widget: wref<inkWidget>) -> Bool {
    let action: CName = widget.GetName();

    if Equals(action, n"Back") {
      this.CloseFullName(true);
      return true;
    };

    if IsDefined(this.fullNamePanel) { 
      return false; 
    };

    switch action {
      case n"SearchLots":
        if this.searching {
          this.CloseSearch(true);
        } else {
          this.OpenSearch();
        };
        break;
      case n"Catalog":
        if this.selling {
          this.OpenCatalog();
          if NotEquals(widget, this.catalogTab.GetRootWidget()) { 
            this.SetCursorOverWidget(this.catalogTab.GetRootWidget()); 
          };
        };
        break;
      case n"Sell":
        if !this.selling && this.ShouldShowSellButton() {
          this.OpenGarage();

          if NotEquals(widget, this.sellTab.GetRootWidget()) { 
            this.SetCursorOverWidget(this.sellTab.GetRootWidget()); 
          };
        };
        break;
      case n"PrevLot":
        this.SelectLot((this.vehicleIndex + ArraySize(this.rows) - 1) % ArraySize(this.rows));
        break;
      case n"NextLot":
        this.SelectLot((this.vehicleIndex + 1) % ArraySize(this.rows));
        break;
      case n"PrevVersion":
      case n"NextVersion":
        let count = ArraySize(this.vehiclesStock[this.vehicleIndex].variants);
        this.vehicleVariantIndex = (this.vehicleVariantIndex + count + (Equals(action, n"PrevVersion") ? -1 : 1)) % count;
        if this.searching {
          this.BlurSearch();
          this.RememberSearchChoice();
        };
        this.ShowDealerCurrentPage();
        break;
      case n"FullName":
        this.ShowFullName(GetLocalizedTextByKey(this.vehiclesStock[this.vehicleIndex].variants[this.vehicleVariantIndex].record.DisplayName()), widget);
        break;
      case n"Buy":
        if !this.editingSearch && !this.selling && this.detail.IsVisible() && this.buy.IsEnabled() {
          if this.searching {
            this.BlurSearch();
            this.RememberSearchChoice();
          };
          this.DealerBuyCurrentVehicle();
        };
        break;
    };
  }

  private func DealerBuyCurrentVehicle() {
    let bundle = this.vehiclesStock[this.vehicleIndex];
    let vehicle = bundle.variants[this.vehicleVariantIndex];
    let id = vehicle.record.GetID();
    let result = this.purchaseSystem.BuyVehicle(this.playerPuppet, bundle, vehicle);
    if Equals(result, VehicleTradeResult.Completed) {
      GameObject.PlaySoundEvent(this.playerPuppet, n"ui_menu_item_bought");
      let bb = GameInstance.GetBlackboardSystem(GetGameInstance()).Get(GetAllBlackboardDefs().VehiclePurchaseData);
      bb.SetVariant(GetAllBlackboardDefs().VehiclePurchaseData.PurchasedVehicleRecordID, ToVariant(id), true);
    } else {
      VirtualCarDealerTradePopup.Show(this, result, id);
    };
    this.ShowDealerCurrentPage();
  }

  private func OpenCatalog() {
    this.selling = false;
    this.garage.RemoveAllChildren();
    this.garage.SetVisible(false);
    this.catalog.SetVisible(true);
    this.catalogTab.Select(true);

    if IsDefined(this.sellTab) { 
      this.sellTab.Select(false); 
    };

    this.lots.SetVisible(ArraySize(this.rows) > 0);
    this.SetSponsorVisible(ArraySize(this.rows) == 0);
    if ArraySize(this.rows) > 0 {
      this.rows[this.vehicleIndex].Select(true);
      this.ShowDealerCurrentPage();
      if !this.revealLot {
        this.listScroll.SetScrollPosition(this.listPosition);
        this.restoreScroll = this.listPosition > 0.0;
      };
    } else {
      this.RefreshBalance();
      this.catalog.RemoveAllChildren();
      
      let known = this.ShouldShowSellButton() && IsDefined(this.purchaseSystem.m_vehicleSystem);
      let vehicles: array<ref<AutofixerItemData>>;
      
      if known { 
        vehicles = this.purchaseSystem.GetOwnedVehiclesData(); 
      };

      this.ShowEmpty(this.catalog, false, known, ArraySize(vehicles) > 0);
    };
  }

  private func OpenGarage() {
    if !this.ShouldShowSellButton() { 
      return; 
    };

    if this.searching {
      this.CloseSearch(false);
    } else if IsDefined(this.listScroll) && !this.restoreScroll && !this.revealLot {
      this.listScroll.UpdateScrollPositionFromScrollArea();
      this.listPosition = this.listScroll.GetScrollPosition();
    };
    this.selling = true;
    if IsDefined(this.searchHint) {
      this.searchHint.SetVisible(false);
    };
    this.catalog.SetVisible(false);
    this.garage.SetVisible(true);
    this.lots.SetVisible(false);
    this.catalogTab.Select(false);
    this.sellTab.Select(true);
    this.RefreshBalance();
    let vehicles: array<ref<AutofixerItemData>>;
    if IsDefined(this.purchaseSystem.m_vehicleSystem) {
      vehicles = this.purchaseSystem.GetOwnedVehiclesData();
    };
    this.SetSponsorVisible(ArraySize(vehicles) == 0);
    if ArraySize(vehicles) == 0 {
      this.ShowEmpty(this.garage, true, true, ArraySize(this.vehiclesStock) > 0);
      return;
    };
    let title = DealerWidgets.Text(this.garage, GetLocalizedTextByKey(n"Mod-Car-Dealer-Garage"), 60, n"MainColors.White");
    title.SetMargin(44.0, 8.0, 0.0, 0.0);
    let vehicle = DealerWidgets.Text(this.garage, GetLocalizedTextByKey(n"Mod-Car-Dealer-Vehicle"), 36, n"MainColors.White", n"Regular");
    vehicle.SetMargin(68.0, 98.0, 0.0, 0.0);
    let payout = DealerWidgets.Text(this.garage, GetLocalizedTextByKey(n"Mod-Car-Dealer-Payout"), 36, n"MainColors.White", n"Regular");
    payout.SetMargin(1640.0, 98.0, 0.0, 0.0);
    payout.SetSize(338.0, 54.0);
    payout.SetFitToContent(false);
    payout.SetHorizontalAlignment(textHorizontalAlignment.Right);
    this.Rule(this.garage, 32.0, 154.0, 2496.0, 2.0);
    let host = DealerWidgets.Canvas(this.garage, n"GarageList", 32.0, 158.0, 2496.0, 720.0);
    let data = new AutofixerPageData();
    data.page = this;
    data.vehicles = vehicles;
    host.SetUserData(data);
    this.SpawnFromExternal(host, r"base\\gameplay\\gui\\autofixer.inkwidget", n"AutofixerManager:CarDealer.AutofixerVirtualController");
  }

  private func ShowEmpty(parent: ref<inkCanvas>, sell: Bool, known: Bool, neighbor: Bool) {
    let group = new inkVerticalPanel();
    group.SetFitToContent(true);
    DealerWidgets.Center(group);
    group.SetMargin(0.0, -30.0, 0.0, 0.0);
    group.Reparent(parent);
    let both = !sell && known && !neighbor;
    let heading = sell ? GetLocalizedTextByKey(n"Mod-Car-Dealer-EmptyGarage") : (both ? GetLocalizedTextByKey(n"Mod-Car-Dealer-EmptyBoth") : DealerTexts.NoDeals1());
    this.EmptyLabel(group, heading, 76, n"Semi-Bold");
    
    // corner-cases check
    if !sell { 
      this.EmptyLabel(group, DealerTexts.NoDeals2(), 46, n"Regular"); 
    };

    if sell || both { 
      this.EmptyLabel(group, GetLocalizedTextByKey(n"Mod-Car-Dealer-GarageHint"), 46, n"Regular"); 
    };
    
    if neighbor {
      let button = this.Button(group, sell ? n"Catalog" : n"Sell", sell ? GetLocalizedTextByKey(n"Mod-Car-Dealer-BrowseCatalog") : GetLocalizedTextByKey(n"Mod-Car-Dealer-OpenGarage"), 0.0, 44.0, 640.0, 88.0);
      button.GetRootWidget().SetHAlign(inkEHorizontalAlign.Center);
    };
  }

  private func SetSponsorVisible(visible: Bool) {
    if IsDefined(this.sponsor) {
      if NotEquals(this.sponsor.IsVisible(), visible) {
         this.sponsor.SetVisible(visible); 
      };
      return;
    };

    if !visible { 
      return; 
    };

    let sponsor: ref<inkHorizontalPanel> = new inkHorizontalPanel();
    sponsor.SetFitToContent(true);
    sponsor.SetAnchor(inkEAnchor.BottomCenter);
    sponsor.SetAnchorPoint(0.5, 1.0);
    sponsor.SetMargin(0.0, 0.0, 0.0, 46.0);
    sponsor.Reparent(this.page);
    this.sponsor = sponsor;
    DealerWidgets.Text(sponsor, DealerTexts.SponsoredBy(), 32, n"MainColors.White");
    let holder = DealerWidgets.Canvas(sponsor, n"Rayfield", 24.0, 0.0, 200.0, 52.0);
    let logo = DealerWidgets.Image(holder, Vector2(200.0, 200.0 * 57.0 / 348.0));
    logo.SetAtlasResource(r"base\\gameplay\\gui\\world\\adverts\\rayfield\\rayfield.inkatlas");
    logo.SetTexturePart(n"logo");
  }

  private func EmptyLabel(parent: ref<inkCompoundWidget>, value: String, size: Int32, style: CName) {
    let label = DealerWidgets.Text(parent, value, size, n"MainColors.White", style);
    label.SetMargin(0.0, 9.0, 0.0, 9.0);
    label.SetHAlign(inkEHorizontalAlign.Center);
    label.SetHorizontalAlignment(textHorizontalAlignment.Center);
    label.SetWrapping(true, 2320.0);
  }

  public func ShowFullName(value: String, target: ref<inkWidget>) {
    if IsDefined(this.fullNamePanel) { 
      return; 
    };

    if this.searching {
      this.BlurSearch();
      this.searchEditor.SetInteractive(false);
    };
    this.returnTarget = target;
    let host = this.selling ? this.garage : this.detail;
    let width = host.GetWidth();
    let height = host.GetHeight();
    host.SetVisible(false);
    this.fullNamePanel = DealerWidgets.Canvas(this.page, n"FullVehicleName", this.selling ? 0.0 : 752.0, this.selling ? 116.0 : 128.0, width, height);
    this.fullNamePanel.SetInteractive(true);
    let frame = DealerWidgets.Canvas(this.fullNamePanel, n"NameScroll", 40.0, 42.0, width - 80.0, height - 190.0);
    frame.SetInteractive(true);
    let lines: ref<inkVerticalPanel>;
    DealerWidgets.Scroll(frame, lines);
    let label = DealerWidgets.Text(lines, value, 58, n"MainColors.White");
    label.SetWrapping(true, width - 120.0, textWrappingPolicy.PerCharacter);
    let back = this.Button(this.fullNamePanel, n"Back", GetLocalizedTextByKey(n"Mod-Car-Dealer-Back"), 40.0, height - 120.0, 350.0, 82.0);
    this.SetCursorOverWidget(back.GetRootWidget());
    if !this.searching {
      this.RegisterToGlobalInputCallback(n"OnPreOnPress", this, n"OnNameBackPress");
      this.RegisterToGlobalInputCallback(n"OnPreOnRelease", this, n"OnNameBackRelease");
    };
  }

  protected cb func OnNameBackPress(evt: ref<inkPointerEvent>) -> Bool {
    if IsDefined(this.fullNamePanel) && (evt.IsAction(n"cancel") || evt.IsAction(n"back")) {
      evt.Handle();
      evt.Consume();
    };
  }

  protected cb func OnNameBackRelease(evt: ref<inkPointerEvent>) -> Bool {
    if IsDefined(this.fullNamePanel) && (evt.IsAction(n"cancel") || evt.IsAction(n"back")) {
      evt.Handle();
      evt.Consume();
      this.CloseFullName(true);
    };
  }

  private func CloseFullName(restore: Bool) {
    if !IsDefined(this.fullNamePanel) { 
      return; 
    };

    if this.searching {
      this.searchEditor.SetInteractive(true);
    } else {
      this.UnregisterFromGlobalInputCallback(n"OnPreOnPress", this, n"OnNameBackPress");
      this.UnregisterFromGlobalInputCallback(n"OnPreOnRelease", this, n"OnNameBackRelease");
    };
   
    (this.fullNamePanel.GetParentWidget() as inkCompoundWidget).RemoveChild(this.fullNamePanel);
    this.fullNamePanel = null;
    
    if restore {
      let host = this.selling ? this.garage : this.detail;
      host.SetVisible(true);
    };

    if restore && IsDefined(this.returnTarget) { 
      this.SetCursorOverWidget(this.returnTarget); 
    };
    this.returnTarget = null;
  }

  @if(!ModuleExists("CarDealer.Sell"))
  private final func ShouldShowSellButton() -> Bool = true

  @if(ModuleExists("CarDealer.Sell"))
  private final func ShouldShowSellButton() -> Bool = false
}

@addField(Computer)
public let dealerSearchOwner: wref<CarDealerContentController>;

@addField(Computer)
public let dealerSearchExitDown: Bool;

// UI_Exit also reaches the world device directly. Swallow the paired release
// even if Back already dismissed this computer's search in the Ink callback.
@wrapMethod(InteractiveDevice)
protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
  if Equals(ListenerAction.GetName(action), n"UI_Exit") {
    let computer = this as Computer;
    if IsDefined(computer) {
      let pressed = ListenerAction.IsButtonJustPressed(action);
      let released = ListenerAction.IsButtonJustReleased(action);
      let active = IsDefined(computer.dealerSearchOwner) && computer.dealerSearchOwner.IsSearchPageVisible();
      if pressed {
        computer.dealerSearchExitDown = active;
      };
      let block = active || (released && computer.dealerSearchExitDown);
      if released {
        computer.dealerSearchExitDown = false;
      };
      if block {
        return true;
      };
    };
  };
  return wrappedMethod(action, consumer);
}

class DealerPageLayout extends inkLogicController {
  public let content: wref<inkCanvas>;
  public let page: wref<inkCanvas>;
  private let scale: Float;

  protected cb func OnArrangeChildrenComplete() -> Bool {
    if !IsDefined(this.content) || !IsDefined(this.page) { 
      return false; 
    };
    
    let size = this.GetRootCompoundWidget().GetChildSize(this.content);
    let design = this.page.GetSize();
    let scale = MinF(size.X / design.X, size.Y / design.Y);
    if scale > 0.0 && NotEquals(scale, this.scale) {
      this.scale = scale;
      this.page.SetScale(Vector2(scale, scale));
      this.page.SetOpacity(1.0);
    };
  }
}
