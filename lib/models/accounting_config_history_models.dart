import 'audit_history_models.dart';

class AccountingConfigHistoryByIdResponse<T> {
  final T? moduleData;
  final int? totalChanges;
  final List<AuditHistoryByIdEntry> history;
  final DateTime? createdAt;
  final String? createdBy;
  final String? createdByType;
  final DateTime? lastModifiedAt;
  final String? lastModifiedBy;
  final String? lastModifiedByType;

  const AccountingConfigHistoryByIdResponse({
    required this.moduleData,
    required this.totalChanges,
    required this.history,
    required this.createdAt,
    required this.createdBy,
    required this.createdByType,
    this.lastModifiedAt,
    this.lastModifiedBy,
    this.lastModifiedByType,
  });

  factory AccountingConfigHistoryByIdResponse.fromJson({
    required Map<String, dynamic> json,
    required T Function(Map<String, dynamic>) moduleDataParser,
  }) {
    return AccountingConfigHistoryByIdResponse(
      moduleData: moduleDataParser(json),
      totalChanges: AuditHistoryResponse.asInt(json['total_changes']),
      history: (json['history'] as List)
          .map((e) => AuditHistoryByIdEntry.fromJson(e))
          .toList(growable: false),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      createdBy: json['created_by']?.toString(),
      createdByType: json['created_by_type']?.toString(),
      lastModifiedAt: DateTime.tryParse(json['last_modified_at']?.toString() ?? ''),
      lastModifiedBy: json['last_modified_by'],
      lastModifiedByType: json['last_modified_by_type'],
    );
  }
}

class CurrencyHistoryByIdResponse {
  final String? id;
  final String? code;
  final String? name;
  final String? symbol;
  final int? precision;

  CurrencyHistoryByIdResponse({
    required this.id,
    required this.code,
    required this.name,
    required this.symbol,
    required this.precision
  });

  factory CurrencyHistoryByIdResponse.fromJson(Map<String, dynamic> json) {
    return CurrencyHistoryByIdResponse(
      id: json['currency_id']?.toString(),
      code: json['currency_code']?.toString(),
      name: json['currency_name']?.toString(),
      symbol: json['currency_symbol']?.toString(),
      precision: AuditHistoryResponse.asInt(json['currency_precision']),
    );
  }
}

class FxRateHistoryByIdResponse {
  final String? id;
  final String? companyUuid;
  final String? companyName;
  final String? fromCurrency;
  final String? toCurrency;
  final double? rate;

  FxRateHistoryByIdResponse({
    required this.id,
    required this.companyUuid,
    required this.companyName,
    required this.fromCurrency,
    required this.toCurrency,
    required this.rate
  });

  factory FxRateHistoryByIdResponse.fromJson(Map<String, dynamic> json) {
    return FxRateHistoryByIdResponse(
      id: json['fx_rate_id']?.toString(),
      companyUuid: json['company_uuid']?.toString(),
      companyName: json['company_name']?.toString(),
      fromCurrency: json['from_currency']?.toString(),
      toCurrency: json['to_currency']?.toString(),
      rate: double.tryParse(json['rate']?.toString() ?? ''),
    );
  }
}

class FiscalYearHistoryByIdResponse {
  final String? id;
  final DateTime? startDate;
  final DateTime? endDate;

  FiscalYearHistoryByIdResponse({
    required this.id,
    required this.startDate,
    required this.endDate
  });

  factory FiscalYearHistoryByIdResponse.fromJson(Map<String, dynamic> json) {
    return FiscalYearHistoryByIdResponse(
      id: json['fiscal_year_id']?.toString(),
      startDate: DateTime.tryParse(json['fiscal_year_start_date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['fiscal_year_end_date']?.toString() ?? ''),
    );
  }
}

class FiscalPeriodHistoryByIdResponse {
  final String? id;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? fiscalYearStartDate;
  final DateTime? fiscalYearEndDate;

  FiscalPeriodHistoryByIdResponse({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.fiscalYearStartDate,
    required this.fiscalYearEndDate
  });

  factory FiscalPeriodHistoryByIdResponse.fromJson(Map<String, dynamic> json) {
    return FiscalPeriodHistoryByIdResponse(
      id: json['fiscal_period_id']?.toString(),
      startDate: DateTime.tryParse(json['fiscal_period_start_date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['fiscal_period_end_date']?.toString() ?? ''),
      fiscalYearStartDate: DateTime.tryParse(json['fiscal_year_start_date']?.toString() ?? ''),
      fiscalYearEndDate: DateTime.tryParse(json['fiscal_year_end_date']?.toString() ?? ''),
    );
  }
}

