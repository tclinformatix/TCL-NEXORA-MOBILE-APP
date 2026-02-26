class FiscalYearModel {
  final String id;
  final String companyId;
  final String companyName;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;
  final bool isClosed;
  final List<FiscalPeriodModel> fiscalPeriods;

  FiscalYearModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.startDate,
    required this.endDate,
    required this.isActive,
    required this.isClosed,
    required this.fiscalPeriods
  });

  factory FiscalYearModel.fromJson(Map<String, dynamic> json) {
    return FiscalYearModel(
      id: (json['id'] ?? '').toString().trim(),
      companyId: (json['company'] ?? '').toString().trim(),
      companyName: (json['company_name'] ?? '').toString().trim(),
      startDate: DateTime.parse(json['start_date']),
      endDate: DateTime.parse(json['end_date']),
      isActive: json['is_active'] ?? false,
      isClosed: json['is_closed'] ?? false,
      fiscalPeriods: (json['fiscal_periods'] as List)
          .map((period) => FiscalPeriodModel.fromJson(period))
          .toList(),
    );
  }
}

class FiscalPeriodModel {
  final String id;
  final String fiscalYearId;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  FiscalPeriodModel({
    required this.id,
    required this.fiscalYearId,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.status
  });

  factory FiscalPeriodModel.fromJson(Map<String, dynamic> json) {
    return FiscalPeriodModel(
      id: (json['id'] ?? '').toString().trim(),
      fiscalYearId: (json['fiscal_year'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      startDate: DateTime.parse(json['start_date']),
      endDate: DateTime.parse(json['end_date']),
      status: (json['status'] ?? '').toString().trim(),
    );
  }
}