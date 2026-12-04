module CarDealer
import CarDealer.Content.CarDealerContentController
import CarDealer.Classes.*
import CarDealer.Controllers.*
import CarDealer.Utils.*
import CarDealer.Transactions.VehicleTradeResult

public class AutofixerItemVirtualController extends inkVirtualCompoundItemController {
  private let m_hoverBackground: wref<inkRectangle>;
  private let m_title: ref<DealerNameController>;
  private let m_icon: ref<DealerImageController>;
  private let m_price: wref<inkText>;
  private let m_showName: wref<CustomHubButton>;
  private let m_button: wref<CustomHubButton>;
  private let m_status: ref<DealerStatus>;
  private let m_data: ref<AutofixerItemData>;

  protected cb func OnInitialize() -> Bool {
    if !IsDefined(this.m_button) {
      this.InitializeWidgets();
      this.RegisterToCallback(n"OnEnter", this, n"OnRowEnter");
      this.RegisterToCallback(n"OnLeave", this, n"OnRowLeave");
    };
    let data = FromVariant<ref<IScriptable>>(this.GetData()) as AutofixerItemData;
    if IsDefined(data) {
      this.BindVehicle(data);
    } else if IsDefined(this.m_data) && IsDefined(this.m_data.viewToken) && this.m_data.viewToken.active {
      this.BindVehicle(this.m_data);
    };
  }

  protected cb func OnRowEnter(evt: ref<inkPointerEvent>) -> Bool {
    if IsDefined(this.m_data) && !this.m_hoverBackground.IsVisible() {
      this.m_hoverBackground.SetVisible(true);
      DealerWidgets.PlayMenuSound(n"ui_menu_hover");
    };
  }

  protected cb func OnRowLeave(evt: ref<inkPointerEvent>) -> Bool {
    if Equals(evt.GetTarget(), this.GetRootWidget()) { 
      this.m_hoverBackground.SetVisible(false); 
    };
  }

  protected cb func OnUninitialize() -> Bool {
    if this.OwnsRowBinding() {
      this.m_data.row = null;
    };
    // Ink can show this row again without sending another OnDataChanged.
    this.m_button.ResetInteraction();
    this.m_showName.ResetInteraction();
    this.m_hoverBackground.SetVisible(false);
  }

  protected cb func OnDataChanged(value: Variant) {
    let data = FromVariant<ref<IScriptable>>(value) as AutofixerItemData;
    this.BindVehicle(data);
  }

  private func OwnsRowBinding() -> Bool {
    let row: wref<AutofixerItemVirtualController> = this;
    return IsDefined(this.m_data) && Equals(this.m_data.row, row);
  }

  private func BindVehicle(data: ref<AutofixerItemData>) {
    if NotEquals(this.m_data, data) {
      if this.OwnsRowBinding() {
        this.m_data.row = null;
      };
      if IsDefined(this.m_button) {
        this.m_button.ResetInteraction();
        this.m_showName.ResetInteraction();
        this.m_hoverBackground.SetVisible(false);
      };
    };
    this.m_data = data;
    if !IsDefined(this.m_button) { return; };
    if IsDefined(this.m_data) {
      this.m_data.row = this;
      this.m_button.SetSoundOwner(this.m_data.viewToken.owner);
      this.m_showName.SetSoundOwner(this.m_data.viewToken.owner);
      this.m_title.SetNameText(this.m_data.title);
      this.m_icon.SetImage(this.m_data.atlasResource, this.m_data.textureName);
      this.RefreshView();

      if this.m_data.restoreFocus { 
        this.RestoreCursor(this.m_data); 
      };
    };
  }

  protected cb func OnFullName(widget: wref<inkWidget>) -> Bool {
    if IsDefined(this.m_data) && IsDefined(this.m_data.viewToken) && IsDefined(this.m_data.viewToken.page) {
      this.m_data.viewToken.page.ShowFullName(this.m_data.title, widget);
    };
  }

  protected cb func OnButtonClick(widget: wref<inkWidget>) -> Bool {
    let current = FromVariant<ref<IScriptable>>(this.GetData()) as AutofixerItemData;
    if IsDefined(current) && NotEquals(current, this.m_data) {
      // Refresh a reassigned row before accepting a click on the new vehicle.
      this.BindVehicle(current);
      return false;
    };
    if !IsDefined(this.m_data) || !IsDefined(this.m_data.viewToken) || !this.m_data.viewToken.active || this.m_data.sold || this.m_data.busy || this.IsTradeBlocked() {
      return false; 
    };
    if IsDefined(this.m_data.row) && !this.OwnsRowBinding() {
      return false;
    };

    this.m_data.row = this;
    this.m_data.busy = true;
    this.m_data.requestSerial += 1u;
    this.m_data.rowIndex = this.GetIndex();
    this.RefreshView();
    let confirm = new AutofixerSellConfirmationEvent();
    confirm.data = this.m_data;
    confirm.requestSerial = this.m_data.requestSerial;
    this.QueueEvent(confirm);
  }

  public func RestoreCursor(data: ref<AutofixerItemData>) {
    if NotEquals(this.m_data, data) { 
      return; 
    };

    data.restoreFocus = false;
    this.RefreshView();
    this.SetCursorOverWidget(this.m_button.GetRootWidget().IsVisible() ? this.m_button.GetRootWidget() : this.GetRootWidget());
  }

  public cb func OnSetCursorOver() -> Bool {
    if IsDefined(this.m_data) {
      this.SetCursorOverWidget(this.m_button.GetRootWidget().IsVisible() ? this.m_button.GetRootWidget() : this.GetRootWidget());
    };
  }

  protected cb func OnAutofixerSellCompletedEvent(evt: ref<AutofixerSellCompletedEvent>) -> Bool {
    if IsDefined(this.m_data) && Equals(evt.data, this.m_data) { 
      this.RefreshView(); 
    };
  }

  protected cb func OnAutofixerSellResultEvent(evt: ref<AutofixerSellResultEvent>) -> Bool {
    if IsDefined(this.m_data) && Equals(evt.data, this.m_data) { 
      this.RefreshView(); 
    }
  }

  private func IsTradeBlocked() -> Bool {
    return Equals(this.m_data.tradeResult, VehicleTradeResult.CompensationPending) || Equals(this.m_data.tradeResult, VehicleTradeResult.ReviewRequired);
  }

  private func RefreshView() {
    let sold: Bool = this.m_data.sold;
    let blocked: Bool = this.IsTradeBlocked();
    let amount: String = DealerWidgets.Money(this.m_data.price);
    if sold { 
      amount = "+" + amount; 
    };

    if NotEquals(this.m_price.GetText(), amount) { 
      this.m_price.SetText(amount); 
    };

    this.m_button.SetDisabled(sold || blocked || this.m_data.busy);
    this.m_button.GetRootWidget().SetVisible(!sold && !blocked);

    if sold {
      this.m_status.Show(n"checkmark", GetLocalizedTextByKey(n"Mod-Car-Dealer-Sold"));
    } else {
      if blocked {
        this.m_status.Show(n"ico_exclamation_circle", Equals(this.m_data.tradeResult, VehicleTradeResult.CompensationPending) ? DealerTexts.PendingStatus() : DealerTexts.ReviewStatus());
      } else {
        this.m_status.Show(n"", "");
      };
    };
  }

  private func InitializeWidgets() {
    let root: ref<inkCompoundWidget> = this.GetRootCompoundWidget();
    root.SetInteractive(true);
    root.SetChildOrder(inkEChildOrder.Forward);

    this.m_hoverBackground = DealerWidgets.Fill(root, n"MainColors.MildBlue", 0.16);
    this.m_hoverBackground.SetInteractive(false);
    this.m_hoverBackground.SetVisible(false);

    let line = DealerWidgets.Canvas(root, n"Rule", 0.0, 150.0, 2456.0, 2.0);
    DealerWidgets.Fill(line, n"MainColors.Grey", 0.55);
    
    this.m_icon = DealerImageController.Create(root, n"GarageImage", 22.0, 14.0, 268.0, 124.0);
    this.m_showName = CustomHubButton.Add(root, n"FullName", GetLocalizedTextByKey(n"Mod-Car-Dealer-FullName"), 1250.0, 36.0, 320.0, 76.0, this, n"OnFullName");
    this.m_showName.SetRowAction();
    this.m_showName.RegisterToCallback(n"OnEnter", this, n"OnRowEnter");
    this.m_showName.GetRootWidget().SetVisible(false);
    this.m_title = DealerNameController.Create(root, 336.0, 0.0, 1220.0, 150.0, 48, this.m_showName.GetRootWidget(), 894.0);
    this.m_price = DealerWidgets.Text(root, "", 42, n"MainColors.Gold");
    this.m_price.SetFitToContent(false);
    this.m_price.SetOverflowPolicy(textOverflowPolicy.None);
    this.m_price.SetMargin(1560.0, 0.0, 0.0, 0.0);
    this.m_price.SetSize(386.0,150.0);
    this.m_price.SetHorizontalAlignment(textHorizontalAlignment.Right);
    this.m_price.SetVerticalAlignment(textVerticalAlignment.Center);
    this.m_button = CustomHubButton.Add(root, n"ButtonSell", GetLocalizedText("LocKey#17848"), 2072.0, 34.0, 340.0, 80.0, this, n"OnButtonClick");
    this.m_button.SetRowAction();
    this.m_button.RegisterToCallback(n"OnEnter", this, n"OnRowEnter");
    this.m_status = DealerStatus.Create(root, 1980.0, 0.0, 476.0, 150.0, 36);
  }
}
