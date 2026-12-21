import 'asset_setup_models.dart';
import '../common/erp_utils_models.dart';

// An asset: the list row, the record in full, and the rules that decide which
// fields it carries.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

double? _number(dynamic value) => double.tryParse(_text(value));

List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList(growable: false)
    : const [];

/// The configurable fields of an asset by the key the API takes, in the order
/// the server declares them. A sub category's rules name them by label.
const assetFieldLabels = <String, String>{
  'brand': 'Brand',
  'model': 'Model / Model Number',
  'serial_no': 'Serial Number',
  'year_of_manufacture': 'Year of Manufacture',
  'chassis_no': 'Chassis Number',
  'engine_no': 'Engine Number',
  'registration_no': 'Registration / License Plate',
  'registration_expiry': 'Registration Expiry Date',
  'address': 'Physical Address / Location',
  'land_area': 'Land Area',
  'land_area_unit': 'Land Area Unit',
  'gps_coordinates': 'GPS Coordinates',
  'ip_address': 'IP Address',
  'mac_address': 'MAC Address',
  'hostname': 'Hostname',
  'os_version': 'Operating System / Firmware',
  'capacity': 'Capacity / Power Rating',
  'capacity_unit': 'Capacity Unit',
  'purchase_date': 'Purchase Date',
  'purchase_cost': 'Purchase Cost',
  'warranty_end_date': 'Warranty End Date',
  'insurance_policy_no': 'Insurance Policy Number',
  'insurance_expiry': 'Insurance Expiry Date',
  'insured_value': 'Insured / Sum Assured Value',
  'requires_fuel_log': 'Requires Fuel Log',
  'requires_meter_log': 'Requires Meter Log',
  'requires_work_log': 'Requires Work Log',
};

/// The key of the field a rule calls [name], which may be its label or already
/// its key.
String? assetFieldKey(String name) {
  final needle = name.trim().toLowerCase();
  if (assetFieldLabels.containsKey(needle)) return needle;
  for (final entry in assetFieldLabels.entries) {
    if (entry.value.toLowerCase() == needle) return entry.key;
  }
  return null;
}

/// How a field is typed in.
enum AssetFieldInput {
  text,
  longText,
  integer,
  decimal,
  date,
  landUnit,
  toggle,
}

AssetFieldInput assetFieldInput(String key) => switch (key) {
  'registration_expiry' ||
  'purchase_date' ||
  'warranty_end_date' ||
  'insurance_expiry' => AssetFieldInput.date,
  'year_of_manufacture' => AssetFieldInput.integer,
  'land_area' ||
  'capacity' ||
  'purchase_cost' ||
  'insured_value' => AssetFieldInput.decimal,
  'land_area_unit' => AssetFieldInput.landUnit,
  'requires_fuel_log' ||
  'requires_meter_log' ||
  'requires_work_log' => AssetFieldInput.toggle,
  'address' => AssetFieldInput.longText,
  _ => AssetFieldInput.text,
};

/// Whether a field is about buying or covering the asset, which is shown apart
/// from what the asset is.
bool assetFieldIsPurchase(String key) =>
    key.startsWith('purchase_') ||
    key.startsWith('warranty_') ||
    key.startsWith('insur');

/// The fields [schema] asks for: the required ones first, then in the server's
/// order. Hidden ones are left out.
List<String> assetFieldsAsked(Map<String, String> schema) {
  final asked = [
    for (final key in assetFieldLabels.keys)
      if (schema.containsKey(key) && schema[key] != 'HIDDEN') key,
  ];
  return [
    ...asked.where((key) => schema[key] == 'REQUIRED'),
    ...asked.where((key) => schema[key] != 'REQUIRED'),
  ];
}

/// Field key to level, from the rules of a class. A later rule for the same
/// field wins, so give the category's after the sub category's.
Map<String, String> assetRuleSchema(Iterable<AssetFieldRule> rules) => {
  for (final rule in rules) ?assetFieldKey(rule.field): rule.level,
};

/// The statuses the server lets an asset move to from each status. Assigned,
/// disposed, sold and lost assets cannot be moved by hand.
const assetStatusMoves = <String, List<String>>{
  'DRAFT': ['ACTIVE'],
  'ACTIVE': [
    'IDLE',
    'BREAKDOWN',
    'UNDER_MAINTENANCE',
    'DISPOSED',
    'SOLD',
    'LOST',
  ],
  'IDLE': ['ACTIVE', 'UNDER_MAINTENANCE', 'DISPOSED', 'SOLD'],
  'BREAKDOWN': ['UNDER_MAINTENANCE', 'ACTIVE'],
  'UNDER_MAINTENANCE': ['ACTIVE', 'IDLE'],
};

/// A sub category in a picker, with the fields it asks an asset for.
class AssetSubCategoryOption extends ErpOption {
  /// Field key to `REQUIRED`, `OPTIONAL` or `HIDDEN`.
  final Map<String, String> rules;

  const AssetSubCategoryOption({
    required super.id,
    required super.label,
    this.rules = const {},
  });

  factory AssetSubCategoryOption.fromJson(Map<String, dynamic> json) {
    List<AssetFieldRule> rules(String key) =>
        _maps(json[key]).map(AssetFieldRule.fromJson).toList(growable: false);
    return AssetSubCategoryOption(
      id: _text(json['id'] ?? json['pk']),
      label: _text(json['name']),
      rules: assetRuleSchema([
        ...rules('asset_sub_category_field_requirements'),
        ...rules('inherited_field_requirements'),
      ]),
    );
  }
}

/// One row of the asset list.
class AssetRow {
  final String id;
  final String code;
  final String name;
  final String? categoryName;
  final String? subCategoryName;
  final String status;
  final double? purchaseCost;
  final String? purchaseDate;
  final String? location;
  final String? custodian;

  /// Only an idle or disposed asset may be deleted.
  final bool canDelete;

  const AssetRow({
    required this.id,
    required this.code,
    required this.name,
    this.categoryName,
    this.subCategoryName,
    this.status = '',
    this.purchaseCost,
    this.purchaseDate,
    this.location,
    this.custodian,
    this.canDelete = false,
  });

  factory AssetRow.fromJson(Map<String, dynamic> json) => AssetRow(
    id: _text(json['id']),
    code: _text(json['asset_code']),
    name: _text(json['name']),
    categoryName: _optional(json['category_name']),
    subCategoryName: _optional(json['sub_category_name']),
    status: _text(json['status']),
    purchaseCost: _number(json['purchase_cost']),
    purchaseDate: _optional(json['purchase_date']),
    location: _optional(json['current_location']),
    custodian: _optional(json['custodian']),
    canDelete: json['can_delete'] == true,
  );
}

/// The category's depreciation settings, as they apply to one asset.
class AssetDepreciation {
  final bool isDepreciable;

  /// The method's display name.
  final String? method;
  final int? usefulLifeMonths;
  final double? residualPercent;
  final double? rate;
  final String? convention;

  const AssetDepreciation({
    this.isDepreciable = false,
    this.method,
    this.usefulLifeMonths,
    this.residualPercent,
    this.rate,
    this.convention,
  });

  factory AssetDepreciation.fromJson(Map<String, dynamic> json) =>
      AssetDepreciation(
        isDepreciable: json['is_depreciable'] == true,
        method: _optional(json['depreciation_method']),
        usefulLifeMonths: _number(json['useful_life_months'])?.round(),
        residualPercent: _number(json['residual_percent']),
        rate: _number(json['depreciation_rate']),
        convention: _optional(json['convention']),
      );
}

/// One time the asset was handed to someone or somewhere.
class AssetAssignmentEntry {
  final String? from;
  final String? to;
  final String? status;
  final String? location;
  final String? project;
  final String? operator;
  final String? condition;
  final String? notes;

  const AssetAssignmentEntry({
    this.from,
    this.to,
    this.status,
    this.location,
    this.project,
    this.operator,
    this.condition,
    this.notes,
  });

  factory AssetAssignmentEntry.fromJson(Map<String, dynamic> json) =>
      AssetAssignmentEntry(
        from: _optional(json['assigned_from']),
        to: _optional(json['assigned_to']),
        status: _optional(json['status']),
        location: _optional(json['location']),
        project: _optional(json['project']),
        operator: _optional(json['operator']),
        condition: _optional(json['condition']),
        notes: _optional(json['notes']),
      );
}

/// One person who has been responsible for the asset.
class AssetCustodianEntry {
  final String name;
  final String? designation;
  final String? from;
  final String? to;

  const AssetCustodianEntry({
    required this.name,
    this.designation,
    this.from,
    this.to,
  });

  factory AssetCustodianEntry.fromJson(Map<String, dynamic> json) {
    final person = json['custodian_information'];
    final details = person is Map
        ? ErpEmployee.fromJson(Map<String, dynamic>.from(person))
        : null;
    return AssetCustodianEntry(
      name: details?.label ?? _text(json['custodian']),
      designation: details?.designation,
      from: _optional(json['assigned_from']),
      to: _optional(json['assigned_to']),
    );
  }
}

/// One status the asset has been put in.
class AssetStatusEntry {
  final String status;

  /// Already formatted by the server.
  final String at;

  const AssetStatusEntry({required this.status, required this.at});

  factory AssetStatusEntry.fromJson(Map<String, dynamic> json) =>
      AssetStatusEntry(
        status: _text(json['current_status']),
        at: _text(json['created_at']),
      );
}

/// An asset in full.
class AssetRecord {
  final String id;
  final String companyId;
  final String companyName;
  final String code;
  final String name;
  final String categoryName;
  final String subCategoryName;
  final String status;
  final String statusLabel;

  final String? locationId;
  final String? location;
  final String? projectId;
  final String? project;
  final String? custodianId;
  final String? custodian;

  /// The fields this asset's class asks for, without the hidden ones.
  final Map<String, String> schema;

  /// The values of the configurable fields, by key, as the server sent them.
  final Map<String, dynamic> values;

  /// The display name of the land area unit.
  final String? landUnitLabel;

  final AssetDepreciation depreciation;
  final List<AssetAssignmentEntry> assignments;
  final List<AssetCustodianEntry> custodians;
  final List<AssetStatusEntry> statuses;

  final bool canEdit;
  final bool canDelete;

  const AssetRecord({
    required this.id,
    required this.companyId,
    this.companyName = '',
    required this.code,
    required this.name,
    this.categoryName = '',
    this.subCategoryName = '',
    this.status = '',
    this.statusLabel = '',
    this.locationId,
    this.location,
    this.projectId,
    this.project,
    this.custodianId,
    this.custodian,
    this.schema = const {},
    this.values = const {},
    this.landUnitLabel,
    this.depreciation = const AssetDepreciation(),
    this.assignments = const [],
    this.custodians = const [],
    this.statuses = const [],
    this.canEdit = false,
    this.canDelete = false,
  });

  /// A field's value as text, empty when it has none.
  String text(String key) => _text(values[key]);

  bool flag(String key) => values[key] == true;

  factory AssetRecord.fromJson(Map<String, dynamic> json) {
    final requirements = json['field_requirements'];
    final depreciation = json['asset_depreciation'];
    return AssetRecord(
      id: _text(json['id']),
      companyId: _text(json['company']),
      companyName: _text(json['company_name']),
      code: _text(json['asset_code']),
      name: _text(json['name']),
      categoryName: _text(json['category_name']),
      subCategoryName: _text(json['sub_category_name']),
      status: _text(json['status']),
      statusLabel: _text(json['status_display']),
      locationId: _optional(json['current_location']),
      location: _optional(json['current_location_name']),
      projectId: _optional(json['project']),
      // The server's project name comes through empty; its code does not.
      project: _optional(json['project_name']) ?? _optional(json['project']),
      custodianId: _optional(json['custodian']),
      custodian: _optional(json['custodian_name']),
      schema: {
        if (requirements is Map)
          for (final entry in requirements.entries)
            if (_text(entry.value).toUpperCase() != 'HIDDEN')
              entry.key.toString(): _text(entry.value).toUpperCase(),
      },
      values: {for (final key in assetFieldLabels.keys) key: json[key]},
      landUnitLabel: _optional(json['land_area_unit_display']),
      depreciation: depreciation is Map
          ? AssetDepreciation.fromJson(Map<String, dynamic>.from(depreciation))
          : const AssetDepreciation(),
      assignments: _maps(
        json['asset_assignment_history'],
      ).map(AssetAssignmentEntry.fromJson).toList(growable: false),
      custodians: _maps(
        json['asset_custodian_history'],
      ).map(AssetCustodianEntry.fromJson).toList(growable: false),
      statuses: _maps(
        json['asset_status_history'],
      ).map(AssetStatusEntry.fromJson).toList(growable: false),
      canEdit: json['can_edit'] == true,
      canDelete: json['can_delete'] == true,
    );
  }
}
