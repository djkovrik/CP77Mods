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
    };

    this.OpenCatalog();
    
    let layout: ref<DealerPageLayout> = new DealerPageLayout();
    layout.content = content;
    layout.page = this.page;
    viewport.AttachController(layout);
  }

  protected cb func OnArrangeChildrenComplete() -> Bool {
    if this.restoreScroll && !this.selling && IsDefined(this.listScroll) {
      this.restoreScroll = false;
      this.listScroll.SetScrollPosition(this.listPosition);
    };
  }

  protected cb func OnUninitialize() -> Bool {
    this.CloseFullName(false);
    this.listScroll = null;
    ArrayClear(this.rows);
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
    
    let label: ref<inkText> = DealerWidgets.Text(this.lots, GetLocalizedTextByKey(n"Mod-Car-Dealer-Lots"), 46, n"MainColors.White");
    label.SetMargin(20.0, 23.0, 0.0, 0.0);
    
    let count = ArraySize(this.vehiclesStock);
    
    if count > 1 {
      this.Button(this.lots, n"PrevLot", "", 230.0, 22.0, 76.0, 68.0).SetArrow(true);
      this.Button(this.lots, n"NextLot", "", 526.0, 22.0, 76.0, 68.0).SetArrow(false);
    };

    let counter: ref<inkCanvas> = DealerWidgets.Canvas(this.lots, n"Counter", 310.0, 12.0, 212.0, 86.0);
    this.lotNumber = DealerWidgets.Text(counter, "", 43, n"MainColors.White");
    DealerWidgets.Center(this.lotNumber);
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
      title.SetNameText(GetLocalizedTextByKey(bundle.variants[0].record.DisplayName()));
      this.Rule(root, 0.0, 118.0, 672.0, 2.0);
      ArrayPush(this.rows, row);
      i += 1;
    };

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
      this.SelectLot(StringToInt(NameToString(widget.GetName())));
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
    this.listScroll.EnsureVisible(this.rows[index].GetRootWidget());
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
        this.ShowDealerCurrentPage();
        break;
      case n"FullName":
        this.ShowFullName(GetLocalizedTextByKey(this.vehiclesStock[this.vehicleIndex].variants[this.vehicleVariantIndex].record.DisplayName()), widget);
        break;
      case n"Buy":
        if !this.selling && this.buy.IsEnabled() {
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
      this.listScroll.SetScrollPosition(this.listPosition);
      this.restoreScroll = this.listPosition > 0.0;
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

    if IsDefined(this.listScroll) {
      this.listScroll.UpdateScrollPositionFromScrollArea();
      this.listPosition = this.listScroll.GetScrollPosition();
    };
    this.selling = true;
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
    this.RegisterToGlobalInputCallback(n"OnPreOnPress", this, n"OnNameBackPress");
    this.RegisterToGlobalInputCallback(n"OnPreOnRelease", this, n"OnNameBackRelease");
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

    this.UnregisterFromGlobalInputCallback(n"OnPreOnPress", this, n"OnNameBackPress");
    this.UnregisterFromGlobalInputCallback(n"OnPreOnRelease", this, n"OnNameBackRelease");
   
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
