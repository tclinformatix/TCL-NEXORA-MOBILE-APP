import '../common/erp_utils_models.dart';

/// The asset module's choice lists, read from a utils answer by the key the
/// server sends them under.
extension AssetChoices on ErpStatic {
  Map<String, String> get fields => choice('asset_field_choices');
  Map<String, String> get levels => choice('asset_field_requirement_level');
  Map<String, String> get depreciationMethods =>
      choice('asset_depreciation_method');
  Map<String, String> get conventions =>
      choice('asset_depreciation_convention');
  Map<String, String> get landUnits => choice('land_area_units');
  Map<String, String> get requestTypes => choice('request_type');
  Map<String, String> get durationTypes => choice('duration_type');
  Map<String, String> get meterTypes => choice('meter_type');
  Map<String, String> get fuelTypes => choice('fuel_type');
  Map<String, String> get fuelUnits => choice('fuel_unit');
}
