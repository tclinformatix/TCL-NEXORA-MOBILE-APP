import 'package:nexora/models/accounting_config_company_model.dart';

const sampleResponse = {
  "companies": [
    {
      "id": "edf8f245-144c-4ba9-bfa3-053a71aaf7db",
      "reference_id": "1",
      "reference_source": "hrm",
      "company_name": "Tanvir Constructions Limited",
      "company_legal_name": "Tanvir Constructions Limited",
      "company_short_name": "TCL",
      "company_type": "LC",
      "company_status": "ACTIVE",
      "address_line1": "Rahman's Regnum Center, (10th floor) Plot # 191/1",
      "address_line2": "Tejgaon-Gulshan Link Road, Tejgaon C/A",
      "city": "Dhaka",
      "state_province": "",
      "postal_code": "1207",
      "country": "BD",
      "health": "active",
      "last_synced_at": "2026-01-29T15:05:03.180928+06:00",
      "created_at": "2026-01-29T15:05:03.180928+06:00"
    }
  ],
  "fiscal_years": [
    {
      "id": "f5cda9f8-e489-4043-beb4-032004a91ad0",
      "company": "edf8f245-144c-4ba9-bfa3-053a71aaf7db",
      "company_name": "Tanvir Constructions Limited",
      "start_date": "2025-01-01",
      "end_date": "2025-12-31",
      "is_active": false,
      "is_closed": false,
      "fiscal_periods": [
        {
          "id": "14355052-7725-4e22-a94e-e2e09526dc9f",
          "fiscal_year": "f5cda9f8-e489-4043-beb4-032004a91ad0",
          "name": "2025-12",
          "start_date": "2025-12-01",
          "end_date": "2025-12-31",
          "status": "OPEN"
        },
        {
          "id": "adf2c29f-6b00-43e5-8875-738391b7ea45",
          "fiscal_year": "f5cda9f8-e489-4043-beb4-032004a91ad0",
          "name": "2025-11",
          "start_date": "2025-11-01",
          "end_date": "2025-11-30",
          "status": "OPEN"
        }
      ]
    },
    {
      "id": "0f1cd7a4-c49e-4f50-ba97-da0100a7bb64",
      "company": "edf8f245-144c-4ba9-bfa3-053a71aaf7db",
      "company_name": "Tanvir Constructions Limited",
      "start_date": "2026-01-01",
      "end_date": "2026-12-31",
      "is_active": false,
      "is_closed": false,
      "fiscal_periods": [
        {
          "id": "80d64075-bbd8-495c-a59e-ceed9d475f01",
          "fiscal_year": "0f1cd7a4-c49e-4f50-ba97-da0100a7bb64",
          "name": "2026-01",
          "start_date": "2026-01-01",
          "end_date": "2026-01-31",
          "status": "OPEN"
        },
        {
          "id": "553c1311-3d4b-499d-a1f5-cac2471efce2",
          "fiscal_year": "0f1cd7a4-c49e-4f50-ba97-da0100a7bb64",
          "name": "2026-02",
          "start_date": "2026-02-01",
          "end_date": "2026-02-28",
          "status": "OPEN"
        }
      ]
    }
  ],
  "entity_types": [
    [
      "LOCATION",
      "Location/Branch"
    ],
    [
      "SISTER_CONCERN",
      "Sister Concern"
    ],
    [
      "PROJECT",
      "Project"
    ],
    [
      "DEPARTMENT",
      "Department"
    ],
    [
      "COST_CENTER",
      "Cost Center"
    ]
  ]
};

class AccountingConfigUtilsModel {
  final List<AccountingConfigCompanyModel> accountingConfigCompanies;
  final List<FiscalYearModel> fiscalYears;
  final List<List<String>> entityTypes;

  AccountingConfigUtilsModel({
    required this.accountingConfigCompanies,
    required this.fiscalYears,
    required this.entityTypes
  });

  factory AccountingConfigUtilsModel.fromJson(Map<String, dynamic> json) {
    return AccountingConfigUtilsModel(
      accountingConfigCompanies: (json['companies'] as List)
          .map((company) => AccountingConfigCompanyModel.fromJson(company))
          .toList(),
      fiscalYears: (json['fiscal_years'] as List)
          .map((year) => FiscalYearModel.fromJson(year))
          .toList(),
      entityTypes: (json['entity_types'] as List)
          .map((type) => List<String>.from(type))
          .toList(),
    );
  }
}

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