const sampleResponse = [
  {
    "pk": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
    "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
    "company_name": "Tanvir Constructions Limited",
    "code_format": "HIERARCHICAL",
    "spacing_strategy": "INTELLIGENT",
    "get_spacicing_strategy_display": "Intelligent (Auto-adjust based on level)",
    "max_hierarchy_depth": 5,
    "allow_transactions_on_header": false,
    "coa_type": "SINGLE",
    "sync_depth": 0,
    "coa_entity_type": null,
    "coa_entity_type_display": null,
    "enforce_parent_type_match": true,
    "fiscal_year_start_month": 1,
    "fiscal_year_start_day": 1,
    "currency": 2,
    "currency_code": "BDT",
    "enable_multi_currency": false,
    "industry_template": "",
    "created_at": "2026-02-15T12:06:23.130905+06:00",
    "updated_at": "2026-02-15T12:06:43.336408+06:00"
  }
];

const Map<String,dynamic> defaultConfig = {
  "code_format": "HIERARCHICAL",
  "spacing_strategy": "INTELLIGENT",
  "get_spacicing_strategy_display": "Intelligent (Auto-adjust based on level)",
  "max_hierarchy_depth": 5,
  "allow_transactions_on_header": false,
  "coa_type": "SINGLE",
  "sync_depth": 0,
  "coa_entity_type": null,
  "coa_entity_type_display": null,
  "enforce_parent_type_match": true,
  "fiscal_year_start_month": 1,
  "fiscal_year_start_day": 1,
  "currency": 0,
  "currency_code": null,
  "enable_multi_currency": false,
  "industry_template": "",
  "created_at": null,
  "updated_at": null
};

class AccountingConfig {
  final String? primaryKey;
  final String? companyUuid;
  final String? companyName;
  final String? codeFormat;
  final String? spacingStrategy;
  final String? getSpacingStrategyDisplay;
  final int? maxHierarchyDepth;
  final bool? allowTransactionsOnHeader;
  final String? coaType;
  final int? syncDepth;
  final String? coaEntityType;
  final String? coaEntityTypeDisplay;
  final bool? enforceParentTypeMatch;
  final int? fiscalYearStartMonth;
  final int? fiscalYearStartDay;
  final int? currency;
  final String? currencyCode;
  final bool? enableMultiCurrency;
  final String? industryTemplate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AccountingConfig({
    required this.primaryKey,
    required this.companyUuid,
    required this.companyName,
    required this.codeFormat,
    required this.spacingStrategy,
    required this.getSpacingStrategyDisplay,
    required this.maxHierarchyDepth,
    required this.allowTransactionsOnHeader,
    required this.coaType,
    required this.syncDepth,
    required this.coaEntityType,
    required this.coaEntityTypeDisplay,
    required this.enforceParentTypeMatch,
    required this.fiscalYearStartMonth,
    required this.fiscalYearStartDay,
    required this.currency,
    required this.currencyCode,
    required this.enableMultiCurrency,
    required this.industryTemplate,
    required this.createdAt,
    required this.updatedAt
  });

  factory AccountingConfig.fromJson(Map<String, dynamic> json) {
    return AccountingConfig(
      primaryKey: json['pk'],
      companyUuid: json['company'],
      companyName: json['company_name'],
      codeFormat: json['code_format'],
      spacingStrategy: json['spacing_strategy'],
      getSpacingStrategyDisplay: json['get_spacicing_strategy_display'],
      maxHierarchyDepth: json['max_hierarchy_depth'],
      allowTransactionsOnHeader: json['allow_transactions_on_header'],
      coaType: json['coa_type'],
      syncDepth: json['sync_depth'],
      coaEntityType: json['coa_entity_type'],
      coaEntityTypeDisplay: json['coa_entity_type_display'],
      enforceParentTypeMatch: json['enforce_parent_type_match'],
      fiscalYearStartMonth: json['fiscal_year_start_month'],
      fiscalYearStartDay: json['fiscal_year_start_day'],
      currency: json['currency'],
      currencyCode: json['currency_code'],
      enableMultiCurrency: json['enable_multi_currency'],
      industryTemplate: json['industry_template'],
      createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString())
    );
  }

  factory AccountingConfig.fromDefault({required String companyUuid, required String companyName}) {
    const data = defaultConfig;
    return AccountingConfig(
      primaryKey: companyUuid,
      companyUuid: companyUuid,
      companyName: companyName,
      codeFormat: data['code_format'],
      spacingStrategy: data['spacing_strategy'],
      getSpacingStrategyDisplay: data['get_spacicing_strategy_display'],
      maxHierarchyDepth: data['max_hierarchy_depth'],
      allowTransactionsOnHeader: data['allow_transactions_on_header'],
      coaType: data['coa_type'],
      syncDepth: data['sync_depth'],
      coaEntityType: data['coa_entity_type'],
      coaEntityTypeDisplay: data['coa_entity_type_display'],
      enforceParentTypeMatch: data['enforce_parent_type_match'],
      fiscalYearStartMonth: data['fiscal_year_start_month'],
      fiscalYearStartDay: data['fiscal_year_start_day'],
      currency: data['currency'],
      currencyCode: data['currency_code'],
      enableMultiCurrency: data['enable_multi_currency'],
      industryTemplate: data['industry_template'],
      createdAt: null,
      updatedAt: null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pk': primaryKey,
      'company': companyUuid,
      'company_name': companyName,
      'code_format': codeFormat,
      'spacing_strategy': spacingStrategy,
      'get_spacicing_strategy_display': getSpacingStrategyDisplay,
      'max_hierarchy_depth': maxHierarchyDepth,
      'allow_transactions_on_header': allowTransactionsOnHeader,
      'coa_type': coaType,
      'sync_depth': syncDepth,
      'coa_entity_type': coaEntityType,
      'coa_entity_type_display': coaEntityTypeDisplay,
      'enforce_parent_type_match': enforceParentTypeMatch,
      'fiscal_year_start_month': fiscalYearStartMonth,
      'fiscal_year_start_day': fiscalYearStartDay,
      'currency': currency,
      'currency_code': currencyCode,
      'enable_multi_currency': enableMultiCurrency,
      'industry_template': industryTemplate,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String()
    };
  }
}

class AccountingConfigsResponseModel {
  final List<AccountingConfig> configs;

  AccountingConfigsResponseModel({required this.configs});

  factory AccountingConfigsResponseModel.fromData(dynamic data) {
    final List<AccountingConfig> configs = [];

    if (data is List) {
      for (final item in data) {
        configs.add(AccountingConfig.fromJson(item as Map<String, dynamic>));
      }
    }
    else {
      configs.add(AccountingConfig.fromJson(data));
    }

    return AccountingConfigsResponseModel(configs: configs);
  }
}