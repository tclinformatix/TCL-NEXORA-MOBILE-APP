import 'asset_json.dart';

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
    id: assetText(json['id']),
    assetId: assetText(json['asset']),
    assetCode: assetText(json['asset_code']),
    assetName: assetText(json['asset_name']),
    workDate: assetOptionalText(json['work_date']),
    startTime: assetOptionalText(json['start_time']),
    endTime: assetOptionalText(json['end_time']),
    runHours: assetDouble(json['run_hours']),
    projectName: assetOptionalText(json['project_name']),
    costCenterName: assetOptionalText(json['cost_center_name']),
    operatorName: assetOptionalText(json['operator_name']),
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
    id: assetText(json['id']),
    assetId: assetText(json['asset']),
    assetCode: assetText(json['asset_code']),
    assetName: assetText(json['asset_name']),
    meterReadingId: assetOptionalText(json['asset_meter_reading']),
    fuelLogId: assetOptionalText(json['asset_fuel_reading']),
    workDate: assetOptionalText(json['work_date']),
    startTime: assetOptionalText(json['start_time']),
    endTime: assetOptionalText(json['end_time']),
    startMeter: assetDouble(json['start_meter']),
    endMeter: assetDouble(json['end_meter']),
    runHours: assetDouble(json['run_hours']),
    projectId: assetOptionalText(json['project']),
    projectName: assetOptionalText(json['project_name']),
    costCenterId: assetOptionalText(json['cost_center']),
    costCenterName: assetOptionalText(json['cost_center_name']),
    operatorId: assetOptionalText(json['operator']),
    operatorName: assetOptionalText(json['operator_name']),
    description: assetText(json['work_description']),
    remarks: assetText(json['remarks']),
  );
}

/// The run hours of every work log of the company, and of those the filters
/// keep.
class WorkTotals {
  final double? all;
  final double? filtered;

  const WorkTotals({this.all, this.filtered});

  factory WorkTotals.fromJson(Map<String, dynamic> json) => WorkTotals(
    all: assetDouble(json['grand_total_run_hours']),
    filtered: assetDouble(json['filtered_total_run_hours']),
  );
}

/// A meter reading or fuel log an asset already has, for a work log to pick.
class WorkLogReading {
  final String id;
  final String label;

  const WorkLogReading({required this.id, required this.label});
}
