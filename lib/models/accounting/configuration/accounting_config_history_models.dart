import '../../audit_history_models.dart';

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
      id: (json['currency_id'] ?? json['id'])?.toString(),
      code: (json['currency_code'] ?? json['code'])?.toString(),
      name: (json['currency_name'] ?? json['name'])?.toString(),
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
      id: (json['fiscal_year_id'] ?? json['id'])?.toString(),
      startDate: DateTime.tryParse((json['fiscal_year_start_date'] ?? json['start_date'])?.toString() ?? ''),
      endDate: DateTime.tryParse((json['fiscal_year_end_date'] ?? json['end_date'])?.toString() ?? ''),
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
      id: (json['fiscal_period_id'] ?? json['id'])?.toString(),
      startDate: DateTime.tryParse((json['fiscal_period_start_date'] ?? json['start_date'])?.toString() ?? ''),
      endDate: DateTime.tryParse((json['fiscal_period_end_date'] ?? json['end_date'])?.toString() ?? ''),
      fiscalYearStartDate: DateTime.tryParse(json['fiscal_year_start_date']?.toString() ?? ''),
      fiscalYearEndDate: DateTime.tryParse(json['fiscal_year_end_date']?.toString() ?? ''),
    );
  }
}

