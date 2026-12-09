import '../utils_company_model.dart';
import 'package:nexora/utils/json_read.dart';

class AssetFuelLogUtils {
  final Map<String, String> fuelTypes;
  final Map<String, String> fuelUnits;
  final List<UtilsCompanyModel> companies;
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
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      assets: json['assets'] != null
          ? jsonList(json['assets'])
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogUtilsAsset.fromJson)
              .toList(growable: false)
          : null,
      suppliers: json['suppliers'] != null
          ? jsonList(json['suppliers'])
              .whereType<Map<String, dynamic>>()
              .map(AssetFuelLogUtilsSupplier.fromJson)
              .toList(growable: false)
          : null,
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
      id: jsonInt(json['id']),
      assetCode: jsonString(json['asset_code']),
      name: jsonString(json['name']),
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
      id: jsonString(json['id']),
      supplierName: jsonString(json['supplier_name']),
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
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      fuelDate: jsonDate(json['fuel_date']),
      fuelType: jsonString(json['fuel_type']),
      quantity: jsonDouble(json['quantity']),
      unit: jsonString(json['unit']),
      ratePerUnit: jsonDouble(json['rate_per_unit']),
      totalCost: jsonDouble(json['total_cost']),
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
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages']),
      currentPage: jsonInt(json['current_page']),
      pageSize: json['page_size'] as int?,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: jsonList(json['results'])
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
      id: jsonInt(json['id']),
      asset: jsonInt(json['asset']),
      assetCode: jsonString(json['asset_code']),
      assetName: jsonString(json['asset_name']),
      fuelDate: jsonDate(json['fuel_date']),
      fuelType: jsonString(json['fuel_type']),
      quantity: jsonDouble(json['quantity']),
      unit: jsonString(json['unit']),
      ratePerUnit: jsonDouble(json['rate_per_unit']),
      totalCost: jsonDouble(json['total_cost']),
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
      quantity: json['quantity'] != null ? jsonNum(json['quantity']).toDouble() : null,
      unit: json['unit']?.toString(),
      ratePerUnit: json['rate_per_unit'] != null ? jsonNum(json['rate_per_unit']).toDouble() : null,
      totalCost: json['total_cost'] != null ? jsonNum(json['total_cost']).toDouble() : null,
      slipNo: json['slip_no']?.toString(),
    );
  }
}
