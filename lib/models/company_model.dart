import 'package:nexora/utils/json_read.dart';




class CompanyModel {
  final int id;
  final bool isSisterConcern;
  final List<String> sisterCompanies;
  final String companyGroupName;
  final List<String> industriesNames;
  final String? logoUrl;
  final String? bigLogoUrl;
  final String? smallLogoUrl;
  final String? faviconUrl;
  final String name;
  final String legalName;
  final String tradingName;
  final String? shortName;
  final String employeeIdPrefix;
  final String? companyType;
  final String registrationNumber;
  final String taxId;
  final bool isParentCompany;
  final String email;
  final String phone;
  final String? website;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String stateProvince;
  final String postalCode;
  final String country;
  final String description;
  final String? missionStatement;
  final String? visionStatement;
  final String? tagLine;
  final DateTime? foundedDate;
  final String? logo;
  final String? bigLogo;
  final String? smallLogo;
  final String? monochromeLogo;
  final String? favicon;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int companyGroupId;
  final List<int>? industriesIds;


  const CompanyModel({
    required this.id,
    required this.isSisterConcern,
    required this.sisterCompanies,
    required this.companyGroupName,
    required this.industriesNames,
    this.logoUrl,
    this.bigLogoUrl,
    this.smallLogoUrl,
    this.faviconUrl,
    required this.name,
    required this.legalName,
    required this.tradingName,
    this.shortName,
    required this.employeeIdPrefix,
    this.companyType,
    required this.registrationNumber,
    required this.taxId,
    required this.isParentCompany,
    required this.email,
    required this.phone,
    this.website,
    required this.addressLine1,
    required this.addressLine2,
    required this.city,
    required this.stateProvince,
    required this.postalCode,
    required this.country,
    required this.description,
    this.missionStatement,
    this.visionStatement,
    this.tagLine,
    required this.foundedDate,
    this.logo,
    this.bigLogo,
    this.smallLogo,
    this.monochromeLogo,
    this.favicon,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.companyGroupId,
    this.industriesIds,
  });

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    return CompanyModel(
      id: (json['id'] is int) ? jsonInt(json['id']) : int.tryParse('${json['id']}') ?? 0,
      isSisterConcern: json['is_sister_concern'] ?? false,
      sisterCompanies: (json['sister_companies'] is List)
          ? List<String>.from(jsonList(json['sister_companies']).map((e) => e.toString().trim()))
          : <String>[],
      companyGroupName: (json['company_group_name'] ?? '').toString().trim(),
      industriesNames: (json['industries_names'] is List)
          ? List<String>.from(jsonList(json['industries_names']).map((e) => e.toString().trim()))
          : <String>[],
      logoUrl: (json['logo_url'] ?? '').toString().trim(),
      bigLogoUrl: (json['big_logo_url'] ?? '').toString().trim(),
      smallLogoUrl: (json['small_logo_url'] ?? '').toString().trim(),
      faviconUrl: (json['favicon_url'] ?? '').toString().trim(),
      name: (json['name'] ?? json['company_name'] ?? '').toString().trim(),
      legalName: (json['legal_name'] ?? '').toString().trim(),
      tradingName: (json['trading_name'] ?? '').toString().trim(),
      shortName: (json['short_name'] ?? '').toString().trim(),
      employeeIdPrefix: (json['employee_id_prefix'] ?? '').toString().trim(),
      companyType: (json['company_type'] ?? '').toString().trim(),
      registrationNumber: (json['registration_number'] ?? '').toString().trim(),
      taxId: (json['tax_id'] ?? '').toString().trim(),
      isParentCompany: json['is_parent_company'] ?? false,
      email: (json['email'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      website: (json['website'] ?? '').toString().trim(),
      addressLine1: (json['address_line1'] ?? '').toString().trim(),
      addressLine2: (json['address_line2'] ?? '').toString().trim(),
      city: (json['city'] ?? '').toString().trim(),
      stateProvince: (json['state_province'] ?? '').toString().trim(),
      postalCode: (json['postal_code'] ?? '').toString().trim(),
      country: (json['country'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      missionStatement: (json['mission_statement'] ?? '').toString().trim(),
      visionStatement: (json['vision_statement'] ?? '').toString().trim(),
      tagLine: (json['tag_line'] ?? '').toString().trim(),
      foundedDate: json['founded_date'] == null ? null : jsonDate(json['founded_date']).toLocal(),
      logo: (json['logo'] ?? '').toString().trim(),
      bigLogo: (json['big_logo'] ?? '').toString().trim(),
      smallLogo: (json['small_logo'] ?? '').toString().trim(),
      monochromeLogo: (json['monochrome_logo'] ?? '').toString().trim(),
      favicon: (json['favicon'] ?? '').toString().trim(),
      status: (json['status'] ?? '').toString().trim(),
      createdAt: jsonDate(json['created_at']).toLocal(),
      updatedAt: jsonDate(json['updated_at']).toLocal(),
      companyGroupId: json['company_group'] != null ? (json['company_group'] is int)
          ? jsonInt(json['company_group'])
          : int.tryParse('${json['company_group']}') ?? 0 : 0,
      industriesIds: (json['industries'] is List)
          ? List<int>.from(jsonList(json['industries']).map((e) => e as int))
          : null,
    );
  }
}
