import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';

import '../utils_company_model.dart';
import 'package:nexora/utils/json_read.dart';

class AssetWorkLogUtils {
  final List<UtilsCompanyModel> companies;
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
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? jsonList(json['assets'])
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsAsset.fromJson)
              .toList(growable: false)
          : const [],
      projects: json['projects'] != null
          ? jsonList(json['projects'])
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsProject.fromJson)
              .toList(growable: false)
          : const [],
      costCenters: json['cost_centers'] != null
          ? jsonList(json['cost_centers'])
              .whereType<Map<String, dynamic>>()
              .map(AssetWorkLogUtilsCostCenter.fromJson)
              .toList(growable: false)
          : const [],
      operators: json['operators'] != null
          ? jsonList(json['operators'])
              .whereType<Map<String, dynamic>>()
              .map(UtilsEmployeeModel.fromJson)
              .toList(growable: false)
          : const [],
      meterReadings: json['asset_meter_reading'] != null
          ? jsonList(json['asset_meter_reading'])
              .whereType<Map<String, dynamic>>()
              .map(AssetMeterReadingListItem.fromJson)
              .toList(growable: false)
          : const [],
      fuelLogs: json['asset_fuel_log'] != null
          ? jsonList(json['asset_fuel_log'])
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogListItem.fromJson)
              .toList(growable: false)
          : const [],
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
      id: jsonInt(json['id']),
      assetCode: jsonString(json['asset_code']),
      name: jsonString(json['name']),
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
      projectCode: jsonString(json['project_code']),
      projectName: jsonString(json['project_name']),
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
      id: jsonString(json['id']),
      costCenterName: jsonString(json['cost_center_name']),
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
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      workDate: jsonDate(json['work_date']),
      startTime: jsonString(json['start_time']),
      endTime: jsonString(json['end_time']),
      runHours: jsonDouble(json['run_hours']),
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
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages']),
      currentPage: jsonInt(json['current_page']),
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: jsonList(json['results'])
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
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      assetMeterReading: json['asset_meter_reading'] as int?,
      assetFuelReading: json['asset_fuel_reading'] as int?,
      workDate: jsonDate(json['work_date']),
      startTime: jsonString(json['start_time']),
      endTime: jsonString(json['end_time']),
      startMeter: json['start_meter'] != null ? double.tryParse(jsonString(json['start_meter'])) : null,
      endMeter: json['end_meter'] != null ? double.tryParse(jsonString(json['end_meter'])) : null,
      runHours: jsonDouble(json['run_hours']),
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
      runHours: json['run_hours'] != null ? jsonNum(json['run_hours']).toDouble() : null,
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      startMeter: json['start_meter'] != null ? jsonNum(json['start_meter']).toDouble() : null,
      endMeter: json['end_meter'] != null ? jsonNum(json['end_meter']).toDouble() : null,
    );
  }
}
