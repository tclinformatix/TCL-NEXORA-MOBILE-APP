import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';

class AssetWorkLogUtils {
  final List<AssetWorkLogUtilsCompany> companies;
  final List<AssetWorkLogUtilsAsset> assets;
  final List<AssetWorkLogUtilsProject> projects;
  final List<AssetWorkLogUtilsCostCenter> costCenters;
  final List<UtilsEmployeeModel> operators;
  final List<AssetMeterReadingListItem> meterReadings;
  final List<AssetFuelLogListItem> fuelLogs;

  AssetWorkLogUtils({
    required this.companies,
    this.assets = const [],
    this.projects = const [],
    this.costCenters = const [],
    this.operators = const [],
    this.meterReadings = const [],
    this.fuelLogs = const [],
  });

  factory AssetWorkLogUtils.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogUtils(
      companies: (json['companies'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(AssetWorkLogUtilsCompany.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? (json['assets'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsAsset.fromJson)
              .toList(growable: false)
          : const [],
      projects: json['projects'] != null
          ? (json['projects'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsProject.fromJson)
              .toList(growable: false)
          : const [],
      costCenters: json['cost_centers'] != null
          ? (json['cost_centers'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsCostCenter.fromJson)
              .toList(growable: false)
          : const [],
      operators: json['operators'] != null
          ? (json['operators'] as List)
              .whereType<Map<String, dynamic>>()
              .map(UtilsEmployeeModel.fromJson)
              .toList(growable: false)
          : const [],
      meterReadings: json['asset_meter_reading'] != null
          ? (json['asset_meter_reading'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetMeterReadingListItem.fromJson)
              .toList(growable: false)
          : const [],
      fuelLogs: json['asset_fuel_log'] != null
          ? (json['asset_fuel_log'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogListItem.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

class AssetWorkLogUtilsCompany {
  final String id;
  final String referenceId;
  final String companyName;

  AssetWorkLogUtilsCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
  });

  factory AssetWorkLogUtilsCompany.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogUtilsCompany(
      id: json['id'].toString(),
      referenceId: json['reference_id'].toString(),
      companyName: json['company_name'].toString(),
    );
  }
}

class AssetWorkLogUtilsAsset {
  final int id;
  final String assetCode;
  final String name;

  AssetWorkLogUtilsAsset({
    required this.id,
    required this.assetCode,
    required this.name,
  });

  factory AssetWorkLogUtilsAsset.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogUtilsAsset(
      id: json['id'] as int,
      assetCode: json['asset_code'].toString(),
      name: json['name'].toString(),
    );
  }

  String get displayLabel => '$name ($assetCode)';
}

class AssetWorkLogUtilsProject {
  final String projectCode;
  final String projectName;

  AssetWorkLogUtilsProject({
    required this.projectCode,
    required this.projectName,
  });

  factory AssetWorkLogUtilsProject.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogUtilsProject(
      projectCode: json['project_code'].toString(),
      projectName: json['project_name'].toString(),
    );
  }

  String get displayLabel => '$projectName ($projectCode)';
}

class AssetWorkLogUtilsCostCenter {
  final String id;
  final String costCenterName;

  AssetWorkLogUtilsCostCenter({
    required this.id,
    required this.costCenterName,
  });

  factory AssetWorkLogUtilsCostCenter.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogUtilsCostCenter(
      id: json['id'].toString(),
      costCenterName: json['cost_center_name'].toString(),
    );
  }
}

class AssetWorkLogListItem {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final DateTime workDate;
  final String startTime;
  final String endTime;
  final double runHours;
  final String? project;
  final String? projectName;
  final String? costCenter;
  final String? costCenterName;
  final String? operator;
  final String? operatorName;

  const AssetWorkLogListItem({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    required this.workDate,
    required this.startTime,
    required this.endTime,
    required this.runHours,
    this.project,
    this.projectName,
    this.costCenter,
    this.costCenterName,
    this.operator,
    this.operatorName,
  });

  factory AssetWorkLogListItem.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogListItem(
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      workDate: DateTime.parse(json['work_date'].toString()),
      startTime: json['start_time'].toString(),
      endTime: json['end_time'].toString(),
      runHours: double.parse(json['run_hours'].toString()),
      project: json['project']?.toString(),
      projectName: json['project_name']?.toString(),
      costCenter: json['cost_center']?.toString(),
      costCenterName: json['cost_center_name']?.toString(),
      operator: json['operator']?.toString(),
      operatorName: json['operator_name']?.toString(),
    );
  }
}

class AssetWorkLogListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetWorkLogListItem> results;
  final double grandTotalRunHours;
  final double filteredTotalRunHours;

  const AssetWorkLogListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
    required this.grandTotalRunHours,
    required this.filteredTotalRunHours,
  });

  factory AssetWorkLogListResponse.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogListResponse(
      count: json['count'] as int,
      totalPages: json['total_pages'] as int,
      currentPage: json['current_page'] as int,
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: (json['results'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AssetWorkLogListItem.fromJson)
          .toList(growable: false),
      grandTotalRunHours: (json['grand_total_run_hours'] as num?)?.toDouble() ?? 0.0,
      filteredTotalRunHours: (json['filtered_total_run_hours'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AssetWorkLogDetail {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final int? assetMeterReading;
  final int? assetFuelReading;
  final DateTime workDate;
  final String startTime;
  final String endTime;
  final double? startMeter;
  final double? endMeter;
  final double runHours;
  final String? project;
  final String? projectName;
  final String? costCenter;
  final String? costCenterName;
  final String? operator;
  final String? operatorName;
  final String? workDescription;
  final String? remarks;

  const AssetWorkLogDetail({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    this.assetMeterReading,
    this.assetFuelReading,
    required this.workDate,
    required this.startTime,
    required this.endTime,
    this.startMeter,
    this.endMeter,
    required this.runHours,
    this.project,
    this.projectName,
    this.costCenter,
    this.costCenterName,
    this.operator,
    this.operatorName,
    this.workDescription,
    this.remarks,
  });

  factory AssetWorkLogDetail.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogDetail(
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      assetMeterReading: json['asset_meter_reading'] as int?,
      assetFuelReading: json['asset_fuel_reading'] as int?,
      workDate: DateTime.parse(json['work_date'].toString()),
      startTime: json['start_time'].toString(),
      endTime: json['end_time'].toString(),
      startMeter: json['start_meter'] != null ? double.tryParse(json['start_meter'].toString()) : null,
      endMeter: json['end_meter'] != null ? double.tryParse(json['end_meter'].toString()) : null,
      runHours: double.parse(json['run_hours'].toString()),
      project: json['project']?.toString(),
      projectName: json['project_name']?.toString(),
      costCenter: json['cost_center']?.toString(),
      costCenterName: json['cost_center_name']?.toString(),
      operator: json['operator']?.toString(),
      operatorName: json['operator_name']?.toString(),
      workDescription: json['work_description']?.toString(),
      remarks: json['remarks']?.toString(),
    );
  }
}

class AssetWorkLogHistoryData {
  final int workLogPk;
  final String? assetName;
  final String? assetCode;
  final String? workDate;
  final double? runHours;
  final String? startTime;
  final String? endTime;
  final double? startMeter;
  final double? endMeter;

  const AssetWorkLogHistoryData({
    required this.workLogPk,
    this.assetName,
    this.assetCode,
    this.workDate,
    this.runHours,
    this.startTime,
    this.endTime,
    this.startMeter,
    this.endMeter,
  });

  factory AssetWorkLogHistoryData.fromJson(Map<String, dynamic> json) {
    return AssetWorkLogHistoryData(
      workLogPk: json['work_log_pk'] as int? ?? 0,
      assetName: json['asset_name']?.toString(),
      assetCode: json['asset_code']?.toString(),
      workDate: json['work_date']?.toString(),
      runHours: json['run_hours'] != null ? (json['run_hours'] as num).toDouble() : null,
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      startMeter: json['start_meter'] != null ? (json['start_meter'] as num).toDouble() : null,
      endMeter: json['end_meter'] != null ? (json['end_meter'] as num).toDouble() : null,
    );
  }
}
