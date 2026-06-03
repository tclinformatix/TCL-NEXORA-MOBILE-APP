class AssetMaintenancePlanUtils {
  final Map<String, String> statuses;
  final List<AssetMaintenancePlanUtilsCompany> companies;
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
          .map(AssetMaintenancePlanUtilsCompany.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? (json['assets'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetMaintenancePlanUtilsAsset.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

class AssetMaintenancePlanUtilsCompany {
  final String id;
  final String referenceId;
  final String companyName;

  AssetMaintenancePlanUtilsCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
  });

  factory AssetMaintenancePlanUtilsCompany.fromJson(Map<String, dynamic> json) {
    return AssetMaintenancePlanUtilsCompany(
      id: json['id'].toString(),
      referenceId: json['reference_id'].toString(),
      companyName: json['company_name'].toString(),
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
      id: json['id'] as int,
      assetCode: json['asset_code'].toString(),
      name: json['name'].toString(),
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
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      name: json['name'].toString(),
      intervalDays: json['interval_days'] as int?,
      intervalHours: json['interval_hours'] != null
          ? double.tryParse(json['interval_hours'].toString())
          : null,
      lastServiceDate: json['last_service_date'] != null
          ? DateTime.tryParse(json['last_service_date'].toString())
          : null,
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? double.tryParse(json['last_service_hour_meter'].toString())
          : null,
      active: json['active'] as bool? ?? false,
      nextDueDate: json['next_due_date'] != null
          ? DateTime.tryParse(json['next_due_date'].toString())
          : null,
      nextDueHours: json['next_due_hours'] != null
          ? double.tryParse(json['next_due_hours'].toString())
          : null,
    );
  }

  // String get statusKey {
  //   if (!active) return 'INACTIVE';
  //   if (nextDueDate == null) return 'ON_TRACK';
  //   final today = DateTime.now();
  //   final todayOnly = DateTime(today.year, today.month, today.day);
  //   final dueOnly = DateTime(nextDueDate!.year, nextDueDate!.month, nextDueDate!.day);
  //   if (dueOnly.isBefore(todayOnly)) return 'OVERDUE';
  //   if (dueOnly.isAtSameMomentAs(todayOnly)) return 'DUE';
  //   return 'ON_TRACK';
  // }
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
      count: json['count'] as int,
      totalPages: json['total_pages'] as int,
      currentPage: json['current_page'] as int,
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: (json['results'] as List)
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
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      name: json['name'].toString(),
      intervalDays: json['interval_days'] as int?,
      intervalHours: json['interval_hours'] != null
          ? double.tryParse(json['interval_hours'].toString())
          : null,
      lastServiceDate: json['last_service_date'] != null
          ? DateTime.tryParse(json['last_service_date'].toString())
          : null,
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? double.tryParse(json['last_service_hour_meter'].toString())
          : null,
      active: json['active'] as bool? ?? false,
      nextDueDate: json['next_due_date'] != null
          ? DateTime.tryParse(json['next_due_date'].toString())
          : null,
      nextDueHours: json['next_due_hours'] != null
          ? double.tryParse(json['next_due_hours'].toString())
          : null,
      status: json['status'].toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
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
          ? (json['interval_hours'] as num).toDouble()
          : null,
      lastServiceDate: json['last_service_date']?.toString(),
      lastServiceHourMeter: json['last_service_hour_meter'] != null
          ? (json['last_service_hour_meter'] as num).toDouble()
          : null,
      active: json['active'] as bool?,
      nextDueDate: json['next_due_date']?.toString(),
      nextDueHours: json['next_due_hours'] != null
          ? (json['next_due_hours'] as num).toDouble()
          : null,
    );
  }
}
