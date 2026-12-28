import '../common/erp_json.dart';

// What an asset did in a day.

/// One row of the work log list.
class WorkLogRow {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String? workDate;
  final String? startTime;
  final String? endTime;
  final double? runHours;
  final String? projectName;
  final String? costCenterName;
  final String? operatorName;

  const WorkLogRow({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.workDate,
    this.startTime,
    this.endTime,
    this.runHours,
    this.projectName,
    this.costCenterName,
    this.operatorName,
  });

  factory WorkLogRow.fromJson(Map<String, dynamic> json) => WorkLogRow(
    id: erpText(json['id']),
    assetId: erpText(json['asset']),
    assetCode: erpText(json['asset_code']),
    assetName: erpText(json['asset_name']),
    workDate: erpOptionalText(json['work_date']),
    startTime: erpOptionalText(json['start_time']),
    endTime: erpOptionalText(json['end_time']),
    runHours: erpDouble(json['run_hours']),
    projectName: erpOptionalText(json['project_name']),
    costCenterName: erpOptionalText(json['cost_center_name']),
    operatorName: erpOptionalText(json['operator_name']),
  );
}

class WorkLogRecord {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;

  /// The meter reading and fuel log the day is booked against.
  final String? meterReadingId;
  final String? fuelLogId;
  final String? workDate;
  final String? startTime;
  final String? endTime;
  final double? startMeter;
  final double? endMeter;
  final double? runHours;
  final String? projectId;
  final String? projectName;
  final String? costCenterId;
  final String? costCenterName;
  final String? operatorId;
  final String? operatorName;
  final String description;
  final String remarks;

  const WorkLogRecord({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.meterReadingId,
    this.fuelLogId,
    this.workDate,
    this.startTime,
    this.endTime,
    this.startMeter,
    this.endMeter,
    this.runHours,
    this.projectId,
    this.projectName,
    this.costCenterId,
    this.costCenterName,
    this.operatorId,
    this.operatorName,
    this.description = '',
    this.remarks = '',
  });

  factory WorkLogRecord.fromJson(Map<String, dynamic> json) => WorkLogRecord(
    id: erpText(json['id']),
    assetId: erpText(json['asset']),
    assetCode: erpText(json['asset_code']),
    assetName: erpText(json['asset_name']),
    meterReadingId: erpOptionalText(json['asset_meter_reading']),
    fuelLogId: erpOptionalText(json['asset_fuel_reading']),
    workDate: erpOptionalText(json['work_date']),
    startTime: erpOptionalText(json['start_time']),
    endTime: erpOptionalText(json['end_time']),
    startMeter: erpDouble(json['start_meter']),
    endMeter: erpDouble(json['end_meter']),
    runHours: erpDouble(json['run_hours']),
    projectId: erpOptionalText(json['project']),
    projectName: erpOptionalText(json['project_name']),
    costCenterId: erpOptionalText(json['cost_center']),
    costCenterName: erpOptionalText(json['cost_center_name']),
    operatorId: erpOptionalText(json['operator']),
    operatorName: erpOptionalText(json['operator_name']),
    description: erpText(json['work_description']),
    remarks: erpText(json['remarks']),
  );
}

/// The run hours of every work log of the company, and of those the filters
/// keep.
class WorkTotals {
  final double? all;
  final double? filtered;

  const WorkTotals({this.all, this.filtered});

  factory WorkTotals.fromJson(Map<String, dynamic> json) => WorkTotals(
    all: erpDouble(json['grand_total_run_hours']),
    filtered: erpDouble(json['filtered_total_run_hours']),
  );
}

/// A meter reading or fuel log an asset already has, for a work log to pick.
class WorkLogReading {
  final String id;
  final String label;

  const WorkLogReading({required this.id, required this.label});
}
