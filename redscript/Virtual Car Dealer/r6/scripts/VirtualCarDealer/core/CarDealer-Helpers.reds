import CarDealer.Transactions.VehicleTradeResult
import CarDealer.Utils.DealerTexts
import CarDealer.Utils.DealerWidgets
import CarDealer.Classes.AutofixerItemData

public class VirtualCarDealerSellingPopup {
  public static func Show(controller: ref<worlduiIGameController>, vehicle: ref<AutofixerItemData>) -> ref<inkGameNotificationToken> {
    let question = GetLocalizedTextByKey(n"Mod-Car-Dealer-Confirm-Sell");
    question = StrReplace(question, "{amount}", DealerWidgets.Money(vehicle.price));
    question = StrReplace(question, "{vehicle}", vehicle.title);
    return GenericMessageNotification.Show(
      controller, 
      GetLocalizedText("LocKey#11447"), 
      question,
      GenericMessageNotificationType.YesNo
    );
  }
}

public class VirtualCarDealerTradePopup {
  public static func Show(controller: ref<worlduiIGameController>, result: VehicleTradeResult, id: TweakDBID) -> Void {
    let message: String = DealerTexts.TradeFailed();
    if Equals(result, VehicleTradeResult.CompensationPending) {
      message = DealerTexts.TradePending();
    } else {
      if Equals(result, VehicleTradeResult.ReviewRequired) {
        message = DealerTexts.TradeReview();
      };
    };
    GenericMessageNotification.Show(controller, GetLocalizedText("LocKey#11447"), s"\(message)\n\(TDBID.ToStringDEBUG(id))", GenericMessageNotificationType.OK);
  }
}
