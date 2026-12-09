import '../utils_company_model.dart';
import 'package:nexora/utils/json_read.dart';

class AssetMeterReadingUtils {
  final Map<String, String> meterTypes;
  final List<UtilsCompanyModel> companies;
  final List<AssetMeterReadingUtilsAsset>? assets;

  AssetMeterReadingUtils({
    required this.meterTypes,
    required this.companies,
    this.assets,
  });

  factory AssetMeterReadingUtils.fromJson(Map<String, dynamic> json) {
    final meterTypesRaw = json['meter_type'];
    final Map<String, String> meterTypes = {};
    if (meterTypesRaw is Map) {
      meterTypesRaw.forEach((k, v) => meterTypes[k.toString()] = v.toString());
    }
    return AssetMeterReadingUtils(
      meterTypes: meterTypes,
      companies: (json['companies'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? jsonList(json['assets'])
              .whereType<Map<String, dynamic>>()
              .map(AssetMeterReadingUtilsAsset.fromJson)
              .toList(growable: false)
          : null,
    );
  }
}

class AssetMeterReadingUtilsAsset {
  final int id;
  final String assetCode;
  final String name;

  AssetMeterReadingUtilsAsset({
    required this.id,
    required this.assetCode,
    required this.name,
  });

  factory AssetMeterReadingUtilsAsset.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingUtilsAsset(
      id: jsonInt(json['id']),
      assetCode: jsonString(json['asset_code']),
      name: jsonString(json['name']),
    );
  }

  String get displayLabel => '$name ($assetCode)';
}

class AssetMeterReadingListItem {
  final int id;
  final int assetId;
  final String assetName;
  final String assetCode;
  final String meterType;
  final double readingValue;
  final DateTime readingAt;
  final bool canDelete;

  const AssetMeterReadingListItem({
    required this.id,
    required this.assetId,
    required this.assetName,
    required this.assetCode,
    required this.meterType,
    required this.readingValue,
    required this.readingAt,
    required this.canDelete,
  });

  factory AssetMeterReadingListItem.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingListItem(
      id: jsonInt(json['id']),
      assetId: jsonInt(json['asset']),
      assetName: json['asset_name'] ?? 'N/A',
      assetCode: jsonString(json['asset_code']),
      meterType: jsonString(json['meter_type']),
      readingValue: jsonDouble(json['reading_value']),
      readingAt: jsonDate(json['reading_at']).toLocal(),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class AssetMeterReadingListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetMeterReadingListItem> results;

  const AssetMeterReadingListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory AssetMeterReadingListResponse.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingListResponse(
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages']),
      currentPage: jsonInt(json['current_page']),
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: jsonList(json['results'])
          .whereType<Map<String, dynamic>>()
          .map(AssetMeterReadingListItem.fromJson)
          .toList(growable: false),
    );
  }
}

class AssetMeterReadingDetail {
  final int id;
  final int asset;
  final String assetCode;
  final String meterType;
  final double readingValue;
  final DateTime readingAt;
  final String? sourceNote;
  final bool canDelete;

  const AssetMeterReadingDetail({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.meterType,
    required this.readingValue,
    required this.readingAt,
    this.sourceNote,
    required this.canDelete,
  });

  factory AssetMeterReadingDetail.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingDetail(
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      meterType: jsonString(json['meter_type']),
      readingValue: jsonDouble(json['reading_value']),
      readingAt: jsonDate(json['reading_at']).toLocal(),
      sourceNote: json['source_note']?.toString(),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class AssetMeterReadingHistoryData {
  final int assetMeterPk;
  final String? assetName;
  final String? meterType;
  final DateTime? readingAt;
  final double? readingValue;
  final String? sourceNote;

  const AssetMeterReadingHistoryData({
    required this.assetMeterPk,
    this.assetName,
    this.meterType,
    this.readingAt,
    this.readingValue,
    this.sourceNote,
  });

  factory AssetMeterReadingHistoryData.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingHistoryData(
      assetMeterPk: json['asset_meter_pk'] as int? ?? 0,
      assetName: json['asset_name']?.toString(),
      meterType: json['meter_type']?.toString(),
      readingAt: json['reading_at'] != null
          ? DateTime.tryParse(jsonString(json['reading_at']))?.toLocal()
          : null,
      readingValue: json['reading_value'] != null
          ? double.tryParse(jsonString(json['reading_value']))
          : null,
      sourceNote: json['source_note']?.toString(),
    );
  }
}
