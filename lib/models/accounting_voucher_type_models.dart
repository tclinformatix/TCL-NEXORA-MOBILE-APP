
import 'package:nexora/models/accounting_config_company_model.dart';
import 'package:nexora/models/accounting_config_fiscal_models.dart';

import 'currency_model.dart';

class VoucherTypeModel {
  final String? id;
  final String companyUuid;
  final String? companyName;
  final String? code;
  final String name;
  final String category;
  final bool? allowManual;
  final String? sequencePrefix;
  final int defaultCurrencyId;
  final String? defaultCurrencyName;
  final Map<String, dynamic>? requiredFields;
  final Map<String, dynamic>? requiredFieldsValues;

  VoucherTypeModel({
    required this.id,
    required this.companyUuid,
    required this.companyName,
    required this.code,
    required this.name,
    required this.category,
    required this.allowManual,
    required this.sequencePrefix,
    required this.defaultCurrencyId,
    required this.defaultCurrencyName,
    required this.requiredFields,
    required this.requiredFieldsValues,
  });

  factory VoucherTypeModel.fromJson(Map<String, dynamic> json) {
    return VoucherTypeModel(
      id: json['id'],
      companyUuid: json['company'],
      companyName: json['company_name'],
      code: json['code'],
      name: json['name'],
      category: json['category'],
      allowManual: json['allow_manual'] as bool,
      sequencePrefix: json['sequence_prefix'],
      defaultCurrencyId: json['default_currency'] as int,
      defaultCurrencyName: json['default_currency_name'],
      requiredFields: json['required_fields'],
      requiredFieldsValues: json['required_fields_values'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company': companyUuid,
      'company_name': companyName,
      'code': code,
      'name': name,
      'category': category,
      'allow_manual': allowManual,
      'sequence_prefix': sequencePrefix,
      'default_currency': defaultCurrencyId,
      'default_currency_name': defaultCurrencyName,
      'required_fields': requiredFields,
      'required_fields_values': requiredFieldsValues,
    };
  }
}

const sample = {
  "journal_entry_statuses": [
    "All",
    "Draft",
    "Resubmitted",
    "Submitted",
    "Posted",
    "Reversed",
    "Archived"
  ],
  "companies": [
    {
      "id": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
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
      "last_synced_at": "2025-10-16T13:03:37.103621+06:00",
      "created_at": "2025-10-14T15:22:39.236413+06:00"
    },
    {
      "id": "f398a5d1-3900-46dc-bbbb-46632a2cd481",
      "reference_id": "2",
      "reference_source": "hrm",
      "company_name": "GGEZ Company",
      "company_legal_name": "GG",
      "company_short_name": "GGEZ",
      "company_type": "River",
      "company_status": "Active",
      "address_line1": "FF",
      "address_line2": "ff23",
      "city": "Dhaka",
      "state_province": "",
      "postal_code": "1207",
      "country": "BD",
      "health": "active",
      "last_synced_at": "2025-10-21T11:17:14.524694+06:00",
      "created_at": "2025-10-21T11:13:20.285405+06:00"
    }
  ],
  "company_journals": [
    {
      "id": "18d46f17-cafa-432a-a1d0-a4518b42d191",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "GJ",
      "name": "General Journal",
      "category": "GENERAL",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {},
      "required_fields_values": {}
    },
    {
      "id": "77c5dd75-c4bd-48a6-a83f-6d6ca97fba90",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "SJ",
      "name": "Sales Journal",
      "category": "SALES",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 6,
      "default_currency_name": "Us Dollar",
      "required_fields": {},
      "required_fields_values": {}
    },
    {
      "id": "65525dc3-b2f4-4f6d-958a-4ad646ae6474",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "SJ1",
      "name": "Sales Journal",
      "category": "SALES",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 6,
      "default_currency_name": "Us Dollar",
      "required_fields": {},
      "required_fields_values": {}
    },
    {
      "id": "6387cc2b-5ebc-4593-abfa-15707b9a135b",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "SAMI",
      "name": "SAMI",
      "category": "GENERAL",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {
        "Bonus": "float"
      },
      "required_fields_values": {
        "Bonus": 1231.23
      }
    },
    {
      "id": "a03d4b8d-80bf-48e4-8c68-14fb4f1c903d",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "SAMI1",
      "name": "SAMI",
      "category": "GENERAL",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {
        "Bonus": "float"
      },
      "required_fields_values": {
        "Bonus": 1231.23
      }
    },
    {
      "id": "8f852374-5a3f-489b-bfa5-e4c085a4fd32",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "ST",
      "name": "Safwan Test",
      "category": "CASH",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {
        "Abc": "string"
      },
      "required_fields_values": {
        "Abc": "abc"
      }
    },
    {
      "id": "35ee8106-3f24-42d2-a76e-6a8345c398b8",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "ST1",
      "name": "Safwan Tests",
      "category": "GENERAL",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {},
      "required_fields_values": {}
    },
    {
      "id": "faab27a3-fcb5-41b8-9458-3aab82c95b70",
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "company_name": "Tanvir Constructions Limited",
      "code": "GJ1",
      "name": "General Journal",
      "category": "GENERAL",
      "allow_manual": true,
      "sequence_prefix": "GEN",
      "default_currency": 1,
      "default_currency_name": "Bangladeshi Taka",
      "required_fields": {},
      "required_fields_values": {}
    }
  ],
  "company_fiscal_period": [
    {
      "2025-07-01 - 2026-06-30": [
        {
          "id": "b8cfc9ba-7c85-4ac6-b1c8-eb6c55812723",
          "fiscal_year": "0c7f2689-0dbb-4471-82d5-c08b7797b4b7",
          "name": "Feb",
          "start_date": "2026-02-01",
          "end_date": "2026-02-28",
          "status": "OPEN"
        },
        {
          "id": "74ad9ef2-fd63-4b30-a6c7-8bbd2cebd87d",
          "fiscal_year": "0c7f2689-0dbb-4471-82d5-c08b7797b4b7",
          "name": "November Period",
          "start_date": "2025-11-01",
          "end_date": "2025-11-30",
          "status": "OPEN"
        }
      ]
    }
  ],
  "company_currency": [
    {
      "id": 1,
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "code": "BDT",
      "name": "Bangladeshi Taka",
      "symbol": "৳",
      "precision": 2
    },
    {
      "id": 6,
      "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "code": "USD",
      "name": "Us Dollar",
      "symbol": "\$",
      "precision": 2
    }
  ],
  "accounting_condigurations": {
    "coa_type": "Multiple COA",
    "entity_types": [
      "Location/Branch",
      "Sister Concern",
      "Project",
      "Department",
      "Cost Center"
    ]
  }
};

class AccountingVoucherUtilsModel {
  final List<String> voucherStatuses;
  final List<AccountingConfigCompanyModel> companies;
  final List<VoucherTypeModel> companyVoucherTypes;
  final List<UtilsCompanyFiscalPeriodModel> companyFiscalPeriods;
  final List<CurrencyModel> companyCurrencies;
  final UtilsAccountingConfigModel accountingConfig;

  AccountingVoucherUtilsModel({
    required this.voucherStatuses,
    required this.companies,
    required this.companyVoucherTypes,
    required this.companyFiscalPeriods,
    required this.companyCurrencies,
    required this.accountingConfig
  });

  factory AccountingVoucherUtilsModel.fromJson(Map<String, dynamic> json) {
    return AccountingVoucherUtilsModel(
      voucherStatuses: List<String>.from(json['journal_entry_statuses']),
      companies: (json['companies'] as List)
          .map((company) => AccountingConfigCompanyModel.fromJson(company))
          .toList(growable: false),
      companyVoucherTypes: json['company_journals'] is Map ? [] : (json['company_journals'] as List)
          .map((voucherType) => VoucherTypeModel.fromJson(voucherType))
          .toList(growable: false),
      companyFiscalPeriods: json['company_fiscal_period'] is Map ? [] : (json['company_fiscal_period'] as List)
          .map((period) => UtilsCompanyFiscalPeriodModel.fromJson(period))
          .toList(growable: false),
      companyCurrencies: json['company_currency'] is Map ? [] : (json['company_currency'] as List)
          .map((currency) => CurrencyModel.fromJson(currency))
          .toList(growable: false),
      accountingConfig: UtilsAccountingConfigModel.fromJson(json['accounting_condigurations'])
    );
  }
}

class VoucherLinesUtilsModel {
  final List<VoucherLinesUtilsAccountModel> accounts;
  final List<VoucherLinesUtilsCostCenterModel> costCenters;

  VoucherLinesUtilsModel({required this.accounts, required this.costCenters});

  factory VoucherLinesUtilsModel.fromJson(Map<String, dynamic> json) {
    return VoucherLinesUtilsModel(
      accounts: (json['accounts'] as List).map((account) => VoucherLinesUtilsAccountModel.fromJson(account)).toList(),
      costCenters: (json['cost_centers'] as List).map((costCenter) => VoucherLinesUtilsCostCenterModel.fromJson(costCenter)).toList(),
    );
  }
}

class VoucherLinesUtilsAccountModel {
  final int id;
  final String code;
  final String name;
  final String accountType;
  final String coaEntityType;
  final String coaEntityId;
  final String coaEntityName;
  final int? parent;
  final String description;
  final bool isActive;
  final bool isHeader;
  final int level;
  final String normalBalance;

  VoucherLinesUtilsAccountModel({required this.id, required this.code, required this.name, required this.accountType, required this.coaEntityType, required this.coaEntityId, required this.coaEntityName, required this.parent, required this.description, required this.isActive, required this.isHeader, required this.level, required this.normalBalance});

  factory VoucherLinesUtilsAccountModel.fromJson(Map<String, dynamic> json) {
    return VoucherLinesUtilsAccountModel(
      id: json['id'],
      code: json['code'],
      name: json['name'],
      accountType: json['account_type'],
      coaEntityType: json['coa_entity_type'],
      coaEntityId: json['coa_entity_id'],
      coaEntityName: json['coa_entity_name'],
      parent: json['parent'],
      description: json['description'],
      isActive: json['is_active'],
      isHeader: json['is_header'],
      level: json['level'],
      normalBalance: json['normal_balance']
    );
  }
}

class VoucherLinesUtilsCostCenterModel {
  final String id;
  final String name;

  VoucherLinesUtilsCostCenterModel({required this.id, required this.name});

  factory VoucherLinesUtilsCostCenterModel.fromJson(Map<String, dynamic> json) {
    return VoucherLinesUtilsCostCenterModel(
      id: json['id'],
      name: json['cost_center_name']
    );
  }
}

class UtilsCompanyFiscalPeriodModel {
  final DateTime? fiscalPeriodStartDate;
  final DateTime? fiscalPeriodEndDate;
  final List<FiscalPeriodModel>? fiscalPeriods;

  UtilsCompanyFiscalPeriodModel({
    required this.fiscalPeriodStartDate,
    required this.fiscalPeriodEndDate,
    required this.fiscalPeriods
  });

  factory UtilsCompanyFiscalPeriodModel.fromJson(Map<String, dynamic> json) {
    final fiscalPeriodStartDate = json.keys.isNotEmpty ? DateTime.parse(json.keys.first.split(' - ')[0]) : null;
    final fiscalPeriodEndDate = json.keys.isNotEmpty ? DateTime.parse(json.keys.first.split(' - ')[1]) : null;
    final fiscalPeriods = json.values.isNotEmpty ? (json.values.first as List).map((e) => FiscalPeriodModel.fromJson(e)).toList() : null;

    return UtilsCompanyFiscalPeriodModel(
      fiscalPeriodStartDate: fiscalPeriodStartDate,
      fiscalPeriodEndDate: fiscalPeriodEndDate,
      fiscalPeriods: fiscalPeriods
    );
  }
}

class UtilsAccountingConfigModel {
  final String? coaType;
  final List<String> entityTypes;

  UtilsAccountingConfigModel({
    required this.coaType,
    required this.entityTypes
  });

  factory UtilsAccountingConfigModel.fromJson(Map<String, dynamic> json) {
    return UtilsAccountingConfigModel(
      coaType: json['coa_type'] is Map ? null : json['coa_type'],
      entityTypes: List<String>.from(json['entity_types']),
    );
  }
}