import '../common/erp_json.dart';

// When an asset is next due for servicing.

/// The statuses by key, for a server that sends no choices.
const assetMaintenanceStatusNames = {
  'ON_TRACK': 'On Track',
  'DUE': 'Due',
  'OVERDUE': 'Overdue',
  'INACTIVE': 'Inactive',
};

/// One row of the maintenance plan list. It has no status, only whether the
/// plan is active.
class MaintenancePlanRow {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String name;
  final int? intervalDays;
  final double? intervalHours;
  final String? lastServiceDate;
  final double? lastServiceHours;
  final bool active;
  final String? nextDueDate;
  final double? nextDueHours;

  const MaintenancePlanRow({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.name = '',
    this.intervalDays,
    this.intervalHours,
    this.lastServiceDate,
    this.lastServiceHours,
    this.active = true,
    this.nextDueDate,
    this.nextDueHours,
  });

  factory MaintenancePlanRow.fromJson(Map<String, dynamic> json) =>
      MaintenancePlanRow(
        id: erpText(json['id']),
        assetId: erpText(json['asset']),
        assetCode: erpText(json['asset_code']),
        assetName: erpText(json['asset_name']),
        name: erpText(json['name']),
        intervalDays: erpInt(json['interval_days']),
        intervalHours: erpDouble(json['interval_hours']),
        lastServiceDate: erpOptionalText(json['last_service_date']),
        lastServiceHours: erpDouble(json['last_service_hour_meter']),
        active: json['active'] != false,
        nextDueDate: erpOptionalText(json['next_due_date']),
        nextDueHours: erpDouble(json['next_due_hours']),
      );
}

class MaintenancePlanRecord {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String name;
  final int? intervalDays;
  final double? intervalHours;
  final String? lastServiceDate;
  final double? lastServiceHours;
  final bool active;
  final String? nextDueDate;
  final double? nextDueHours;

  /// "On Track", "Due", "Overdue" or "Inactive".
  final String status;
  final String? createdAt;
  final String? updatedAt;

  const MaintenancePlanRecord({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.name = '',
    this.intervalDays,
    this.intervalHours,
    this.lastServiceDate,
    this.lastServiceHours,
    this.active = true,
    this.nextDueDate,
    this.nextDueHours,
    this.status = '',
    this.createdAt,
    this.updatedAt,
  });

  /// A plan runs on days or on hours, never both.
  bool get isByDays => intervalDays != null;

  /// The status as its key, such as `ON_TRACK`.
  String get statusKey => status.toUpperCase().replaceAll(' ', '_');

  factory MaintenancePlanRecord.fromJson(Map<String, dynamic> json) =>
      MaintenancePlanRecord(
        id: erpText(json['id']),
        assetId: erpText(json['asset']),
        assetCode: erpText(json['asset_code']),
        assetName: erpText(json['asset_name']),
        name: erpText(json['name']),
        intervalDays: erpInt(json['interval_days']),
        intervalHours: erpDouble(json['interval_hours']),
        lastServiceDate: erpOptionalText(json['last_service_date']),
        lastServiceHours: erpDouble(json['last_service_hour_meter']),
        active: json['active'] != false,
        nextDueDate: erpOptionalText(json['next_due_date']),
        nextDueHours: erpDouble(json['next_due_hours']),
        status: erpText(json['status']),
        createdAt: erpOptionalText(json['created_at']),
        updatedAt: erpOptionalText(json['updated_at']),
      );
}
