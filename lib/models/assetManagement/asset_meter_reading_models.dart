class AssetMeterReadingUtils {
  final Map<String, String> meterTypes;
  final List<AssetMeterReadingUtilsCompany> companies;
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
          .map(AssetMeterReadingUtilsCompany.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? (json['assets'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetMeterReadingUtilsAsset.fromJson)
              .toList(growable: false)
          : null,
    );
  }
}

class AssetMeterReadingUtilsCompany {
  final String id;
  final String referenceId;
  final String companyName;

  AssetMeterReadingUtilsCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
  });

  factory AssetMeterReadingUtilsCompany.fromJson(Map<String, dynamic> json) {
    return AssetMeterReadingUtilsCompany(
      id: json['id'].toString(),
      referenceId: json['reference_id'].toString(),
      companyName: json['company_name'].toString(),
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
      id: json['id'] as int,
      assetCode: json['asset_code'].toString(),
      name: json['name'].toString(),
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
      id: json['id'] as int,
      assetId: json['asset'] as int,
      assetName: json['asset_name'] ?? 'N/A',
      assetCode: json['asset_code'].toString(),
      meterType: json['meter_type'].toString(),
      readingValue: double.parse(json['reading_value'].toString()),
      readingAt: DateTime.parse(json['reading_at'].toString()).toLocal(),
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
      count: json['count'] as int,
      totalPages: json['total_pages'] as int,
      currentPage: json['current_page'] as int,
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: (json['results'] as List)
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
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      meterType: json['meter_type'].toString(),
      readingValue: double.parse(json['reading_value'].toString()),
      readingAt: DateTime.parse(json['reading_at'].toString()).toLocal(),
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
          ? DateTime.tryParse(json['reading_at'].toString())?.toLocal()
          : null,
      readingValue: json['reading_value'] != null
          ? double.tryParse(json['reading_value'].toString())
          : null,
      sourceNote: json['source_note']?.toString(),
    );
  }
}
