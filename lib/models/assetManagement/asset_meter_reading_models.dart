import '../common/erp_json.dart';

// A reading of an asset's hour meter or odometer.

/// The meter types by key, for a server that sends no choices.
const assetMeterTypeNames = {
  'HOUR_METER': 'Hour Meter',
  'ODOMETER': 'Odometer',
};

/// One row of the meter reading list.
class MeterReadingRow {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String meterType;
  final double? value;
  final String? readingAt;

  /// False once a work log uses it.
  final bool canDelete;

  const MeterReadingRow({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.meterType = '',
    this.value,
    this.readingAt,
    this.canDelete = false,
  });

  factory MeterReadingRow.fromJson(Map<String, dynamic> json) =>
      MeterReadingRow(
        id: erpText(json['id']),
        assetId: erpText(json['asset']),
        assetCode: erpText(json['asset_code']),
        assetName: erpText(json['asset_name']),
        meterType: erpText(json['meter_type']),
        value: erpDouble(json['reading_value']),
        readingAt: erpOptionalText(json['reading_at']),
        canDelete: json['can_delete'] == true,
      );
}

class MeterReadingRecord {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String meterType;
  final double? value;
  final String? readingAt;
  final String sourceNote;
  final bool canDelete;

  const MeterReadingRecord({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.meterType = '',
    this.value,
    this.readingAt,
    this.sourceNote = '',
    this.canDelete = false,
  });

  factory MeterReadingRecord.fromJson(Map<String, dynamic> json) =>
      MeterReadingRecord(
        id: erpText(json['id']),
        assetId: erpText(json['asset']),
        assetCode: erpText(json['asset_code']),
        assetName: erpText(json['asset_name']),
        meterType: erpText(json['meter_type']),
        value: erpDouble(json['reading_value']),
        readingAt: erpOptionalText(json['reading_at']),
        sourceNote: erpText(json['source_note']),
        canDelete: json['can_delete'] == true,
      );
}
