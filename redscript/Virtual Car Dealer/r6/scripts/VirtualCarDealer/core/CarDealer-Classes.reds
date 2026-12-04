module CarDealer.Classes
import CarDealer.Transactions.VehicleTradeResult
import CarDealer.Content.CarDealerContentController
import CarDealer.AutofixerItemVirtualController

public class PurchasableVehicleBundle {
  public let cred: Int32;
  public let price: Int32;
  public let variants: array<ref<PurchasableVehicleVariant>>;
}

public class PurchasableVehicleVariant {
  public let record: ref<Vehicle_Record>;
  public let dealerAtlasPath: ResRef;
  public let dealerPartName: CName;
}

public class AutofixerPageData extends inkUserData {
  public let page: wref<CarDealerContentController>;
  public let vehicles: array<ref<AutofixerItemData>>;
}

public class AutofixerViewToken extends IScriptable {
  public let active: Bool;
  public let owner: wref<inkGameController>;
  public let page: wref<CarDealerContentController>;
}

public class AutofixerItemData {
  public let title: String;
  public let price: Int32;
  public let atlasResource: ResRef;
  public let textureName: CName;
  public let vehicleID: TweakDBID;
  public let sold: Bool;
  public let vanilla: Bool;
  public let dealerQuote: Bool;
  public let ownershipStamp: ref<IScriptable>;
  public let busy: Bool;
  public let row: wref<AutofixerItemVirtualController>;
  public let rowIndex: Uint32;
  public let restoreFocus: Bool;
  public let requestSerial: Uint32;
  public let handledSerial: Uint32;
  public let tradeResult: VehicleTradeResult;
  public let viewToken: wref<AutofixerViewToken>;
}

public class AutofixerSellConfirmationEvent extends Event {
  public let data: ref<AutofixerItemData>;
  public let requestSerial: Uint32;
}

public class AutofixerSellConfirmedEvent extends Event {
  public let data: ref<AutofixerItemData>;
}

public class AutofixerSellEvent extends Event {
  public let data: ref<AutofixerItemData>;
  public let requestSerial: Uint32;
}

public class AutofixerSellCompletedEvent extends Event {
  public let data: ref<AutofixerItemData>;
}

public class AutofixerSellResultEvent extends Event {
  public let data: ref<AutofixerItemData>;
}

public class VehiclesListTemplateClassifier extends inkVirtualItemTemplateClassifier {

}

public class DealerBorder extends inkBorder {}
