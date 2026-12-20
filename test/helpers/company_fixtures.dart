import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<CompanyChoice> defaultCompanyTypes = [
  CompanyChoice('PLC', 'Private Limited Company'),
  CompanyChoice('LLC', 'Limited Liability Company'),
  CompanyChoice('NGO', 'Non-Governmental Organization'),
];

const List<CompanyChoice> defaultStatuses = [
  CompanyChoice('ACTIVE', 'Active'),
  CompanyChoice('INACTIVE', 'Inactive'),
  CompanyChoice('SUSPENDED', 'Suspended'),
  CompanyChoice('DISSOLVED', 'Dissolved'),
];

CompanyModel company({
  required int id,
  String name = 'Tanvir Constructions',
  String shortName = '',
  String type = 'PLC',
  String typeDisplay = 'Private Limited Company',
  int? groupId,
  String groupName = '',
  bool isParent = false,
  String city = '',
  String country = '',
  String status = 'ACTIVE',
  String statusDisplay = 'Active',
  String? logoUrl,
  String? smallLogoUrl,
}) => CompanyModel(
  id: id,
  name: name,
  shortName: shortName,
  companyType: type,
  companyTypeDisplay: typeDisplay,
  companyGroupId: groupId,
  companyGroupName: groupName,
  isParentCompany: isParent,
  email: '',
  phone: '',
  city: city,
  country: country,
  status: status,
  statusDisplay: statusDisplay,
  logoUrl: logoUrl,
  smallLogoUrl: smallLogoUrl,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Three companies: a full one (the group's parent), one that is suspended with
/// only a country, and a bare one.
List<CompanyModel> defaultCompanies() => [
  company(
    id: 3,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
    groupId: 7,
    groupName: 'TCL Group',
    isParent: true,
    city: 'Dhaka',
    country: 'BD',
  ),
  company(
    id: 2,
    name: 'Apex Textiles',
    type: 'LLC',
    typeDisplay: 'Limited Liability Company',
    country: 'GB',
    status: 'SUSPENDED',
    statusDisplay: 'Suspended',
  ),
  company(
    id: 1,
    name: 'Bare Co',
    type: 'NGO',
    typeDisplay: 'Non-Governmental Organization',
    status: 'INACTIVE',
    statusDisplay: 'Inactive',
  ),
];

CompanyDetailModel companyDetails({
  required int id,
  String name = 'Tanvir Constructions',
  String companyType = 'PLC',
  String companyTypeDisplay = 'Private Limited Company',
  int? groupId,
  String groupName = '',
  bool isParent = false,
  bool isSister = false,
  List<CompanySister> sisters = const [],
  List<CompanyIndustryOption> industries = const [],
  String status = 'ACTIVE',
  String statusDisplay = 'Active',
  String country = '',
  String city = '',
  String email = '',
  String phone = '',
  String website = '',
  String fullAddress = '',
  String shortName = '',
  String description = '',
  Map<CompanyAsset, String> assetUrls = const {},
}) => CompanyDetailModel(
  id: id,
  name: name,
  shortName: shortName,
  companyType: companyType,
  companyTypeDisplay: companyTypeDisplay,
  companyGroupId: groupId,
  companyGroupName: groupName,
  isParentCompany: isParent,
  isSisterConcern: isSister,
  sisterCompanies: sisters,
  industries: industries,
  status: status,
  statusDisplay: statusDisplay,
  country: country,
  city: city,
  email: email,
  phone: phone,
  website: website,
  fullAddress: fullAddress,
  description: description,
  assetUrls: assetUrls,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

const CompanyIndustryOption itIndustry = CompanyIndustryOption(
  id: 1,
  name: 'Information Technology',
);
const CompanyIndustryOption financeIndustry = CompanyIndustryOption(
  id: 2,
  name: 'Finance',
);

/// The record behind company 3: the TCL Group's parent, with a sister company,
/// two industries and a full contact block.
CompanyDetailModel defaultDetails({int id = 3}) => companyDetails(
  id: id,
  name: 'Tanvir Constructions',
  shortName: 'TCL',
  groupId: 7,
  groupName: 'TCL Group',
  isParent: true,
  sisters: const [CompanySister(id: 2, name: 'Apex Textiles')],
  industries: const [itIndustry, financeIndustry],
  country: 'BD',
  city: 'Dhaka',
  email: 'info@tcl.com',
  phone: '+880 1700 000000',
  website: 'https://tcl.com/',
  fullAddress: 'Road 1, Dhaka, Bangladesh',
  description: 'Builds things.',
);

const List<CompanyGroupOption> defaultGroups = [
  CompanyGroupOption(id: 7, name: 'TCL Group'),
  CompanyGroupOption(id: 8, name: 'Apex Holdings'),
  CompanyGroupOption(id: 9, name: 'Bravo Group'),
];

const List<CompanyIndustryOption> defaultIndustries = [
  itIndustry,
  financeIndustry,
  CompanyIndustryOption(id: 3, name: 'Healthcare'),
  CompanyIndustryOption(id: 4, name: 'Retail'),
];

/// One call to a paged option list.
typedef OptionQuery = ({String? search, Map<String, dynamic>? pageParams});

/// Serves the list, details and option lists, and records what it was asked.
/// A search is applied to the option lists (a case-insensitive "contains") so a
/// test can see results narrow; the company list's search is recorded only.
class FakeCompanyRepository extends Fake implements CompanyRepository {
  List<CompanyModel> companies;
  final Map<int, CompanyDetailModel> detailsById;
  List<CompanyChoice> companyTypes;
  List<CompanyChoice> statuses;
  List<CompanyGroupOption> groups;
  List<CompanyIndustryOption> industries;

  /// Options per page; small by default so "Load More" is reachable.
  int optionPageSize;

  FakeCompanyRepository({
    List<CompanyModel>? companies,
    Map<int, CompanyDetailModel>? detailsById,
    List<CompanyChoice>? companyTypes,
    List<CompanyChoice>? statuses,
    List<CompanyGroupOption>? groups,
    List<CompanyIndustryOption>? industries,
    this.optionPageSize = 2,
  }) : companies = companies ?? defaultCompanies(),
       detailsById = detailsById ?? {3: defaultDetails()},
       companyTypes = companyTypes ?? defaultCompanyTypes,
       statuses = statuses ?? defaultStatuses,
       groups = groups ?? defaultGroups,
       industries = industries ?? defaultIndustries;

  /// One map per `fetchCompanies` call, in order.
  final List<Map<String, dynamic>> listQueries = [];

  /// One map per `fetchUtils` call, in order (the flags that were set).
  final List<Map<String, dynamic>> utilsQueries = [];
  final List<OptionQuery> groupQueries = [];
  final List<OptionQuery> industryQueries = [];
  final List<CompanyFormData> created = [];
  final List<({int id, CompanyFormData data})> updated = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  /// When true, `fetchUtils` waits for the test to complete it.
  bool deferUtils = false;
  final List<Completer<CompanyUtilsResponse>> pendingUtils = [];

  CompanyListResponseModel page(int page, int pageSize) {
    final totalPages = companies.isEmpty
        ? 1
        : (companies.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= companies.length
        ? <CompanyModel>[]
        : companies.skip(start).take(pageSize).toList();
    return CompanyListResponseModel(
      count: companies.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  UtilsPaginatedList<T> _optionPage<T>(
    List<T> all,
    String Function(T) nameOf,
    String key,
    String? search,
    Map<String, dynamic>? pageParams,
  ) {
    final matches = [
      for (final item in all)
        if (search == null ||
            nameOf(item).toLowerCase().contains(search.toLowerCase()))
          item,
    ];
    final pageNo =
        int.tryParse(pageParams?['${key}_page']?.toString() ?? '') ?? 1;
    final start = (pageNo - 1) * optionPageSize;
    final results = matches.skip(start).take(optionPageSize).toList();
    final hasMore = start + optionPageSize < matches.length;
    return UtilsPaginatedList<T>(
      count: matches.length,
      next: hasMore
          ? 'http://x/utils/?$key=true&${key}_page=${pageNo + 1}'
                '${search == null ? '' : '&${key}_search=$search'}'
          : null,
      results: results,
    );
  }

  @override
  Future<CompanyUtilsResponse> fetchUtils({
    bool staticData = false,
    bool companyGroup = false,
    bool industry = false,
    String? companyGroupSearch,
    String? industrySearch,
    Map<String, dynamic>? pageParams,
  }) {
    utilsQueries.add({
      'static': staticData,
      'company_group': companyGroup,
      'industry': industry,
    });
    final error = utilsError;
    if (error != null) return Future.error(error);
    final response = CompanyUtilsResponse(
      companyTypes: staticData ? companyTypes : const [],
      statuses: staticData ? statuses : const [],
      companyGroups: companyGroup
          ? _optionPage(
              groups,
              (g) => g.name,
              'company_group',
              companyGroupSearch,
              pageParams,
            )
          : null,
      industries: industry
          ? _optionPage(
              industries,
              (i) => i.name,
              'industry',
              industrySearch,
              pageParams,
            )
          : null,
    );
    if (deferUtils) {
      final completer = Completer<CompanyUtilsResponse>();
      pendingUtils.add(completer);
      completer.future.ignore();
      // Answered by the test; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<UtilsPaginatedList<CompanyGroupOption>?> fetchCompanyGroupOptions({
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    groupQueries.add((search: search, pageParams: pageParams));
    return _optionPage(
      groups,
      (g) => g.name,
      'company_group',
      search,
      pageParams,
    );
  }

  @override
  Future<UtilsPaginatedList<CompanyIndustryOption>?> fetchIndustryOptions({
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    industryQueries.add((search: search, pageParams: pageParams));
    return _optionPage(
      industries,
      (i) => i.name,
      'industry',
      search,
      pageParams,
    );
  }

  @override
  Future<CompanyListResponseModel> fetchCompanies({
    String? companyType,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_type': companyType,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<CompanyDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ?? companyDetails(id: pk, name: 'Company $pk');
  }

  @override
  Future<CompanyDetailModel> createCompany(CompanyFormData data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return companyDetails(id: 100 + created.length, name: data.name);
  }

  @override
  Future<CompanyDetailModel> updateCompany(int pk, CompanyFormData data) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk];
    detailsById[pk] = companyDetails(
      id: pk,
      name: data.name,
      companyType: data.companyType,
      companyTypeDisplay: data.companyType,
      groupId: data.companyGroupId,
      groupName: previous?.companyGroupName ?? '',
      isParent: data.isParentCompany,
      sisters: previous?.sisterCompanies ?? const [],
      industries: previous?.industries ?? const [],
      status: data.status,
      country: data.country,
      city: data.city,
      email: data.email,
      phone: data.phone,
      website: data.website,
      shortName: data.shortName,
      description: data.description,
    );
    return detailsById[pk]!;
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'Company',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyHistoryByIdData.fromJson,
    );
  }
}
