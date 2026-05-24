class AssetFuelLogUtils {
  final Map<String, String> fuelTypes;
  final Map<String, String> fuelUnits;
  final List<AssetFuelLogUtilsCompany> companies;
  final List<AssetFuelLogUtilsAsset>? assets;
  final List<AssetFuelLogUtilsSupplier>? suppliers;

  AssetFuelLogUtils({
    required this.fuelTypes,
    required this.fuelUnits,
    required this.companies,
    this.assets,
    this.suppliers,
  });

  factory AssetFuelLogUtils.fromJson(Map<String, dynamic> json) {
    Map<String, String> parseStringMap(dynamic raw) {
      final map = <String, String>{};
      if (raw is Map) raw.forEach((k, v) => map[k.toString()] = v.toString());
      return map;
    }

    return AssetFuelLogUtils(
      fuelTypes: parseStringMap(json['fuel_type']),
      fuelUnits: parseStringMap(json['fuel_unit']),
      companies: (json['companies'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(AssetFuelLogUtilsCompany.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? (json['assets'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogUtilsAsset.fromJson)
              .toList(growable: false)
          : null,
      suppliers: json['suppliers'] != null
          ? (json['suppliers'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogUtilsSupplier.fromJson)
              .toList(growable: false)
          : null,
    );
  }
}

class AssetFuelLogUtilsCompany {
  final String id;
  final String referenceId;
  final String companyName;

  AssetFuelLogUtilsCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
  });

  factory AssetFuelLogUtilsCompany.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogUtilsCompany(
      id: json['id'].toString(),
      referenceId: json['reference_id'].toString(),
      companyName: json['company_name'].toString(),
    );
  }
}

class AssetFuelLogUtilsAsset {
  final int id;
  final String assetCode;
  final String name;

  AssetFuelLogUtilsAsset({
    required this.id,
    required this.assetCode,
    required this.name,
  });

  factory AssetFuelLogUtilsAsset.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogUtilsAsset(
      id: json['id'] as int,
      assetCode: json['asset_code'].toString(),
      name: json['name'].toString(),
    );
  }

  String get displayLabel => '$name ($assetCode)';
}

class AssetFuelLogUtilsSupplier {
  final String id;
  final String supplierName;

  AssetFuelLogUtilsSupplier({required this.id, required this.supplierName});

  factory AssetFuelLogUtilsSupplier.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogUtilsSupplier(
      id: json['id'].toString(),
      supplierName: json['supplier_name'].toString(),
    );
  }
}

class AssetFuelLogListItem {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final DateTime fuelDate;
  final String fuelType;
  final double quantity;
  final String unit;
  final double ratePerUnit;
  final double totalCost;
  final String? supplier;
  final String? slipNo;
  final bool canDelete;

  const AssetFuelLogListItem({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    required this.fuelDate,
    required this.fuelType,
    required this.quantity,
    required this.unit,
    required this.ratePerUnit,
    required this.totalCost,
    this.supplier,
    this.slipNo,
    required this.canDelete,
  });

  factory AssetFuelLogListItem.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogListItem(
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      fuelDate: DateTime.parse(json['fuel_date'].toString()),
      fuelType: json['fuel_type'].toString(),
      quantity: double.parse(json['quantity'].toString()),
      unit: json['unit'].toString(),
      ratePerUnit: double.parse(json['rate_per_unit'].toString()),
      totalCost: double.parse(json['total_cost'].toString()),
      supplier: json['supplier']?.toString(),
      slipNo: json['slip_no']?.toString(),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class AssetFuelLogListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetFuelLogListItem> results;
  final double grandTotalCost;
  final double filteredTotalCost;

  const AssetFuelLogListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
    required this.grandTotalCost,
    required this.filteredTotalCost,
  });

  factory AssetFuelLogListResponse.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogListResponse(
      count: json['count'] as int,
      totalPages: json['total_pages'] as int,
      currentPage: json['current_page'] as int,
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: (json['results'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AssetFuelLogListItem.fromJson)
          .toList(growable: false),
      grandTotalCost: (json['grand_total_cost'] as num?)?.toDouble() ?? 0.0,
      filteredTotalCost: (json['filtered_total_cost'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AssetFuelLogDetail {
  final int id;
  final int asset;
  final String assetCode;
  final String assetName;
  final DateTime fuelDate;
  final String fuelType;
  final double quantity;
  final String unit;
  final double ratePerUnit;
  final double totalCost;
  final String? supplier;
  final String? slipNo;
  final String? notes;
  final bool canDelete;

  const AssetFuelLogDetail({
    required this.id,
    required this.asset,
    required this.assetCode,
    required this.assetName,
    required this.fuelDate,
    required this.fuelType,
    required this.quantity,
    required this.unit,
    required this.ratePerUnit,
    required this.totalCost,
    this.supplier,
    this.slipNo,
    this.notes,
    required this.canDelete,
  });

  factory AssetFuelLogDetail.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogDetail(
      id: json['id'] as int,
      asset: json['asset'] as int,
      assetCode: json['asset_code'].toString(),
      assetName: json['asset_name'].toString(),
      fuelDate: DateTime.parse(json['fuel_date'].toString()),
      fuelType: json['fuel_type'].toString(),
      quantity: double.parse(json['quantity'].toString()),
      unit: json['unit'].toString(),
      ratePerUnit: double.parse(json['rate_per_unit'].toString()),
      totalCost: double.parse(json['total_cost'].toString()),
      supplier: json['supplier']?.toString(),
      slipNo: json['slip_no']?.toString(),
      notes: json['notes']?.toString(),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class AssetFuelLogHistoryData {
  final int fuelLogPk;
  final String? assetName;
  final String? fuelDate;
  final String? fuelType;
  final double? quantity;
  final String? unit;
  final double? ratePerUnit;
  final double? totalCost;
  final String? slipNo;

  const AssetFuelLogHistoryData({
    required this.fuelLogPk,
    this.assetName,
    this.fuelDate,
    this.fuelType,
    this.quantity,
    this.unit,
    this.ratePerUnit,
    this.totalCost,
    this.slipNo,
  });

  factory AssetFuelLogHistoryData.fromJson(Map<String, dynamic> json) {
    return AssetFuelLogHistoryData(
      fuelLogPk: json['fuel_log_pk'] as int? ?? 0,
      assetName: json['asset_name']?.toString(),
      fuelDate: json['fuel_date']?.toString(),
      fuelType: json['fuel_type']?.toString(),
      quantity: json['quantity'] != null ? (json['quantity'] as num).toDouble() : null,
      unit: json['unit']?.toString(),
      ratePerUnit: json['rate_per_unit'] != null ? (json['rate_per_unit'] as num).toDouble() : null,
      totalCost: json['total_cost'] != null ? (json['total_cost'] as num).toDouble() : null,
      slipNo: json['slip_no']?.toString(),
    );
  }
}
