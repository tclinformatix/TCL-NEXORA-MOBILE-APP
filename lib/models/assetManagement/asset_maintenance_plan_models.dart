import '../utils_company_model.dart';
import 'package:nexora/utils/json_read.dart';

class AssetMaintenancePlanUtils {
  final Map<String, String> statuses;
  final List<UtilsCompanyModel> companies;
  final List<AssetMaintenancePlanUtilsAsset> assets;

  AssetMaintenancePlanUtils({
    required this.statuses,
    required this.companies,
    this.assets = const [],
  });

  factory AssetMaintenancePlanUtils.fromJson(Map<String, dynamic> json) {
    final statusesRaw = json['asset_maintainance_plan_status'] as Map<String, dynamic>? ?? {};
    return AssetMaintenancePlanUtils(
      statuses: statusesRaw.map((k, v) => MapEntry(k, v.toString())),
      companies: (json['companies'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? jsonList(json['assets'])
              .whereType<Map<String, dynamic>>()
              .map(AssetMaintenancePlanUtilsAsset.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

class AssetMaintenancePlanUtilsAsset {
  final int id;
  final String assetCode;
  final String name;

  AssetMaintenancePlanUtilsAsset({
    required this.id,
    required this.assetCode,
    required this.name,
  });

  factory AssetMaintenancePlanUtilsAsset.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanUtilsAsset(
      id: jsonInt(json['id']),
      assetCode: jsonString(json['asset_code']),
      name: jsonString(json['name']),
    );
  }

  String get displayLabel => '$name ($assetCode)';
}

class AssetMaintenancePlanListItem {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final String name;
  final int? intervalDays;
  final double? intervalHours;
  final DateTime? lastServiceDate;
  final double? lastServiceHourMeter;
  final bool active;
  final DateTime? nextDueDate;
  final double? nextDueHours;

  const AssetMaintenancePlanListItem({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    required this.name,
    this.intervalDays,
    this.intervalHours,
    this.lastServiceDate,
    this.lastServiceHourMeter,
    required this.active,
    this.nextDueDate,
    this.nextDueHours,
  });

  factory AssetMaintenancePlanListItem.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanListItem(
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      name: jsonString(json['name']),
      intervalDays: json['interval_days'] as int?,
      intervalHours: json['interval_hours'] != null
          ? double.tryParse(jsonString(json['interval_hours']))
          : null,
      lastServiceDate: json['last_service_date'] != null
          ? DateTime.tryParse(jsonString(json['last_service_date']))
          : null,
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? double.tryParse(jsonString(json['last_service_hour_meter']))
          : null,
      active: json['active'] as bool? ?? false,
      nextDueDate: json['next_due_date'] != null
          ? DateTime.tryParse(jsonString(json['next_due_date']))
          : null,
      nextDueHours: json['next_due_hours'] != null
          ? double.tryParse(jsonString(json['next_due_hours']))
          : null,
    );
  }
}

class AssetMaintenancePlanListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetMaintenancePlanListItem> results;

  const AssetMaintenancePlanListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory AssetMaintenancePlanListResponse.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanListResponse(
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages']),
      currentPage: jsonInt(json['current_page']),
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: jsonList(json['results'])
          .whereType<Map<String, dynamic>>()
          .map(AssetMaintenancePlanListItem.fromJson)
          .toList(growable: false),
    );
  }
}

class AssetMaintenancePlanDetail {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final String name;
  final int? intervalDays;
  final double? intervalHours;
  final DateTime? lastServiceDate;
  final double? lastServiceHourMeter;
  final bool active;
  final DateTime? nextDueDate;
  final double? nextDueHours;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AssetMaintenancePlanDetail({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    required this.name,
    this.intervalDays,
    this.intervalHours,
    this.lastServiceDate,
    this.lastServiceHourMeter,
    required this.active,
    this.nextDueDate,
    this.nextDueHours,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AssetMaintenancePlanDetail.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanDetail(
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      name: jsonString(json['name']),
      intervalDays: json['interval_days'] as int?,
      intervalHours: json['interval_hours'] != null
          ? double.tryParse(jsonString(json['interval_hours']))
          : null,
      lastServiceDate: json['last_service_date'] != null
          ? DateTime.tryParse(jsonString(json['last_service_date']))
          : null,
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? double.tryParse(jsonString(json['last_service_hour_meter']))
          : null,
      active: json['active'] as bool? ?? false,
      nextDueDate: json['next_due_date'] != null
          ? DateTime.tryParse(jsonString(json['next_due_date']))
          : null,
      nextDueHours: json['next_due_hours'] != null
          ? double.tryParse(jsonString(json['next_due_hours']))
          : null,
      status: jsonString(json['status']),
      createdAt: jsonDate(json['created_at']),
      updatedAt: jsonDate(json['updated_at']),
    );
  }
}

class AssetMaintenancePlanHistoryData {
  final int planPk;
  final String? planName;
  final String? assetName;
  final String? assetCode;
  final int? intervalDays;
  final double? intervalHours;
  final String? lastServiceDate;
  final double? lastServiceHourMeter;
  final bool? active;
  final String? nextDueDate;
  final double? nextDueHours;

  const AssetMaintenancePlanHistoryData({
    required this.planPk,
    this.planName,
    this.assetName,
    this.assetCode,
    this.intervalDays,
    this.intervalHours,
    this.lastServiceDate,
    this.lastServiceHourMeter,
    this.active,
    this.nextDueDate,
    this.nextDueHours,
  });

  factory AssetMaintenancePlanHistoryData.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanHistoryData(
      planPk: json['plan_pk'] as int? ?? 0,
      planName: json['plan_name']?.toString(),
      assetName: json['asset_name']?.toString(),
      assetCode: json['asset_code']?.toString(),
      intervalDays: json['interval_days'] as int?,
      intervalHours: json['interval_hours'] != null
          ? jsonNum(json['interval_hours']).toDouble()
          : null,
      lastServiceDate: json['last_service_date']?.toString(),
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? jsonNum(json['last_service_hour_meter']).toDouble()
          : null,
      active: json['active'] as bool?,
      nextDueDate: json['next_due_date']?.toString(),
      nextDueHours: json['next_due_hours'] != null
          ? jsonNum(json['next_due_hours']).toDouble()
          : null,
    );
  }
}
