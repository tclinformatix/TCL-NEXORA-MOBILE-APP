import 'package:nexora/models/accounting/configuration/accounting_config_company_model.dart';
import 'configuration/accounting_config_fiscal_models.dart';
import 'configuration/currency_model.dart';
import 'package:nexora/utils/json_read.dart';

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
      companyUuid: jsonString(json['company']),
      companyName: json['company_name'],
      code: json['code'],
      name: jsonString(json['name']),
      category: jsonString(json['category']),
      allowManual: jsonBool(json['allow_manual']),
      sequencePrefix: json['sequence_prefix'],
      defaultCurrencyId: jsonInt(json['default_currency']),
      defaultCurrencyName: json['default_currency_name'],
      requiredFields: jsonMapOrNull(json['required_fields']),
      requiredFieldsValues: jsonMapOrNull(json['required_fields_values']),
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
      voucherStatuses: List<String>.from(jsonList(json['journal_entry_statuses'])),
      companies: jsonList(json['companies'])
          .map((company) => AccountingConfigCompanyModel.fromJson(company))
          .toList(growable: false),
      companyVoucherTypes: json['company_journals'] is Map ? [] : jsonList(json['company_journals'])
          .map((voucherType) => VoucherTypeModel.fromJson(voucherType))
          .toList(growable: false),
      companyFiscalPeriods: json['company_fiscal_period'] is Map ? [] : jsonList(json['company_fiscal_period'])
          .map((period) => UtilsCompanyFiscalPeriodModel.fromJson(period))
          .toList(growable: false),
      companyCurrencies: json['company_currency'] is Map ? [] : jsonList(json['company_currency'])
          .map((currency) => CurrencyModel.fromJson(currency))
          .toList(growable: false),
      accountingConfig: UtilsAccountingConfigModel.fromJson(jsonMap(json['accounting_condigurations']))
    );
  }
}

class VoucherLinesUtilsModel {
  final List<VoucherLinesUtilsAccountModel> accounts;
  final List<VoucherLinesUtilsCostCenterModel> costCenters;

  VoucherLinesUtilsModel({required this.accounts, required this.costCenters});

  factory VoucherLinesUtilsModel.fromJson(Map<String, dynamic> json) {
    return VoucherLinesUtilsModel(
      accounts: jsonList(json['accounts']).map((account) => VoucherLinesUtilsAccountModel.fromJson(account)).toList(),
      costCenters: jsonList(json['cost_centers']).map((costCenter) => VoucherLinesUtilsCostCenterModel.fromJson(costCenter)).toList(),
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
      id: jsonInt(json['id']),
      code: jsonString(json['code']),
      name: jsonString(json['name']),
      accountType: jsonString(json['account_type']),
      coaEntityType: jsonString(json['coa_entity_type']),
      coaEntityId: jsonString(json['coa_entity_id']),
      coaEntityName: jsonString(json['coa_entity_name']),
      parent: jsonIntOrNull(json['parent']),
      description: jsonString(json['description']),
      isActive: jsonBool(json['is_active']),
      isHeader: jsonBool(json['is_header']),
      level: jsonInt(json['level']),
      normalBalance: jsonString(json['normal_balance'])
    );
  }
}

class VoucherLinesUtilsCostCenterModel {
  final String id;
  final String name;

  VoucherLinesUtilsCostCenterModel({required this.id, required this.name});

  factory VoucherLinesUtilsCostCenterModel.fromJson(Map<String, dynamic> json) {
    return VoucherLinesUtilsCostCenterModel(
      id: jsonString(json['id']),
      name: jsonString(json['cost_center_name'])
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
      entityTypes: List<String>.from(jsonList(json['entity_types'])),
    );
  }
}

class VoucherTypeHistoryByIdResponse {
  final String id;
  final String code;
  final String name;
  final String sequencePrefix;
  final String companyName;

  VoucherTypeHistoryByIdResponse({
    required this.id,
    required this.code,
    required this.name,
    required this.sequencePrefix,
    required this.companyName
  });

  factory VoucherTypeHistoryByIdResponse.fromJson(Map<String, dynamic> json) => VoucherTypeHistoryByIdResponse(
    id: jsonString(json['id']),
    code: jsonString(json['journal_code']),
    name: jsonString(json['journal_name']),
    sequencePrefix: jsonString(json['journal_sequence_prefix']),
    companyName: jsonString(json['company_name']),
  );
}