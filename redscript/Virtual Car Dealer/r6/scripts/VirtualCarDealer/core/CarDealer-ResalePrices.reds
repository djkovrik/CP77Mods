module CarDealer.System
import CarDealer.Classes.PurchasableVehicleBundle

class VehicleAnalogPrice extends IScriptable {
  public let price: Int32;
  public let ambiguous: Bool;
  public let includesPoor: Bool;
}

class VehicleResalePrices extends IScriptable {
  private let m_bundles: ref<inkHashMap>;
  private let m_analogs: ref<inkHashMap>;

  public func Initialize() -> Void {
    this.m_bundles = new inkHashMap();
    this.m_analogs = new inkHashMap();
    for reference in CarDealerVehiplePricesUpdater.GetVehiclePrices() {
      let price: Int32 = TweakDBInterface.GetInt(reference.vehicleID + t".autofixer", 0);
      if price > 0 {
        this.IndexAnalog(TweakDBInterface.GetVehicleRecord(reference.vehicleID), price);
      };
    };
  }

  public func IndexVariant(id: TweakDBID, bundle: ref<PurchasableVehicleBundle>) -> Void {
    let key: Uint64 = TDBID.ToNumber(id);
    if !this.m_bundles.KeyExist(key) {
      this.m_bundles.Insert(key, bundle);
    };
  }

  public func Estimate(record: ref<Vehicle_Record>, fallback: Int32) -> Double {
    let bundle: ref<PurchasableVehicleBundle> = this.m_bundles.Get(TDBID.ToNumber(record.GetID())) as PurchasableVehicleBundle;
    if IsDefined(bundle) {
      return Cast<Double>(bundle.price);
    };
    let ui: wref<VehicleUIData_Record> = record.VehicleUIData();
    if !this.HasUsableSpecs(ui) {
      return Cast<Double>(fallback);
    };
    let group: ref<inkHashMap> = this.GetAnalogGroup(record, false);
    if IsDefined(group) {
      let analog: ref<VehicleAnalogPrice> = group.Get(TDBID.ToNumber(ui.GetID())) as VehicleAnalogPrice;
      if IsDefined(analog) && !analog.ambiguous {
        if !analog.includesPoor && record.VisualTagsContains(n"Poor") {
          return Cast<Double>(analog.price) * 4.0d / 5.0d;
        };
        return Cast<Double>(analog.price);
      };
    };
    if this.UsesCarScale(record) {
      let powerPerTonne: Double = 1000.0d * Cast<Double>(ui.Horsepower()) / Cast<Double>(ui.Mass());
      return this.PriceByPower(powerPerTonne);
    };
    return Cast<Double>(fallback);
  }

  private func IndexAnalog(record: ref<Vehicle_Record>, price: Int32) -> Void {
    if !IsDefined(record) {
      return;
    };
    let ui: wref<VehicleUIData_Record> = record.VehicleUIData();
    if !this.HasUsableSpecs(ui) {
      return;
    };
    let group: ref<inkHashMap> = this.GetAnalogGroup(record, true);
    if !IsDefined(group) {
      return;
    };
    let key: Uint64 = TDBID.ToNumber(ui.GetID());
    let analog: ref<VehicleAnalogPrice> = group.Get(key) as VehicleAnalogPrice;
    if !IsDefined(analog) {
      analog = new VehicleAnalogPrice();
      analog.price = price;
      group.Insert(key, analog);
    } else if NotEquals(analog.price, price) {
      analog.ambiguous = true;
    };
    analog.includesPoor = analog.includesPoor || record.VisualTagsContains(n"Poor");
  }

  private func GetAnalogGroup(record: ref<Vehicle_Record>, create: Bool) -> ref<inkHashMap> {
    let type: wref<VehicleType_Record> = record.Type();
    let maker: wref<VehicleManufacturer_Record> = record.Manufacturer();
    if !IsDefined(type) || !IsDefined(maker) {
      return null;
    };
    let typeKey: Uint64 = TDBID.ToNumber(type.GetID());
    let makers: ref<inkHashMap> = this.m_analogs.Get(typeKey) as inkHashMap;
    if !IsDefined(makers) {
      if !create {
        return null;
      };
      makers = new inkHashMap();
      this.m_analogs.Insert(typeKey, makers);
    };
    let makerKey: Uint64 = TDBID.ToNumber(maker.GetID());
    let group: ref<inkHashMap> = makers.Get(makerKey) as inkHashMap;
    if create && !IsDefined(group) {
      group = new inkHashMap();
      makers.Insert(makerKey, group);
    };
    return group;
  }

  private func HasUsableSpecs(ui: wref<VehicleUIData_Record>) -> Bool {
    if !IsDefined(ui) || Equals(ui.GetID(), t"Vehicle.VehicleDefaultUIData") {
      return false;
    };
    let power: Float = ui.Horsepower();
    let mass: Float = ui.Mass();
    return power > 0.0 && mass > 0.0 && !(Equals(power, 123.0) && Equals(mass, 1234.0));
  }

  private func UsesCarScale(record: ref<Vehicle_Record>) -> Bool {
    let type: wref<VehicleType_Record> = record.Type();
    if !IsDefined(type) || NotEquals(type.GetID(), t"Vehicle.Car") || record.IsArmoredVehicle() || record.GetWeaponsCount() > 0 || IsDefined(record.TankDriveModelData()) {
      return false;
    };
    let suspension: wref<VehicleTrafficSuspension_Record> = record.TrafficSuspension();
    if !IsDefined(suspension) {
      return false;
    };
    let profile: TweakDBID = suspension.GetID();
    return Equals(profile, t"Vehicle.TrafficSuspension_Standard") || Equals(profile, t"Vehicle.TrafficSuspension_Sport");
  }

  private func PriceByPower(powerPerTonne: Double) -> Double {
    if powerPerTonne < 150.0d { return 19000.0d; };
    if powerPerTonne < 250.0d { return 38500.0d; };
    if powerPerTonne < 350.0d { return 57000.0d; };
    if powerPerTonne < 500.0d { return 75000.0d; };
    return 102000.0d;
  }
}
