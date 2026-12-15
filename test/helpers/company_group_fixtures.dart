import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart' show CancelToken;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_group_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_group_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

/// A 1×1 PNG, so a picked image has real bytes to preview.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// A picked image that exists only in memory.
base class TestImageFile extends PlatformFile {
  TestImageFile(this.name);

  @override
  final String name;

  @override
  Uri get uri => Uri.parse('file:///tmp/$name');

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => tinyPng.length;

  @override
  Future<int?> length() async => tinyPng.length;

  @override
  Future<Uint8List> readAsBytes() async => tinyPng;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(tinyPng);
}

CompanyGroupModel companyGroup({
  required int id,
  String name = 'TCL Group',
  String website = '',
  String country = '',
  String city = '',
  int companyCount = 0,
  String? logoUrl,
  String? smallLogoUrl,
  DateTime? createdAt,
}) => CompanyGroupModel(
  id: id,
  name: name,
  website: website,
  headquartersCountry: country,
  headquartersCity: city,
  companyCount: companyCount,
  logoUrl: logoUrl,
  smallLogoUrl: smallLogoUrl,
  createdAt: createdAt ?? DateTime(2025, 3, 14, 10, 30),
  updatedAt: createdAt ?? DateTime(2025, 3, 14, 10, 30),
);

CompanyGroupDetailModel companyGroupDetails({
  required int id,
  String name = 'TCL Group',
  String description = '',
  String website = '',
  DateTime? foundedDate,
  String country = '',
  String city = '',
  List<CompanyGroupCompany> companies = const [],
  String? logoUrl,
  String? bigLogoUrl,
  String? smallLogoUrl,
  String? faviconUrl,
}) => CompanyGroupDetailModel(
  id: id,
  name: name,
  description: description,
  website: website,
  foundedDate: foundedDate,
  headquartersCountry: country,
  headquartersCity: city,
  logoUrl: logoUrl,
  bigLogoUrl: bigLogoUrl,
  smallLogoUrl: smallLogoUrl,
  faviconUrl: faviconUrl,
  companyCount: companies.length,
  companies: companies,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// Three groups: a full one, one with only a country, and a bare one.
List<CompanyGroupModel> defaultCompanyGroups() => [
  companyGroup(
    id: 3,
    name: 'TCL Group',
    website: 'https://tclgroup.com',
    country: 'BD',
    city: 'Dhaka',
    companyCount: 2,
  ),
  companyGroup(id: 2, name: 'Apex Holdings', country: 'GB', companyCount: 1),
  companyGroup(id: 1, name: 'Bare Group'),
];

/// The record behind group 3.
CompanyGroupDetailModel defaultDetails({int id = 3}) => companyGroupDetails(
  id: id,
  name: 'TCL Group',
  description: 'A diversified holding group.',
  website: 'https://tclgroup.com/',
  foundedDate: DateTime(2018, 4, 2),
  country: 'BD',
  city: 'Dhaka',
  companies: const [
    CompanyGroupCompany(id: 10, name: 'Tanvir Constructions'),
    CompanyGroupCompany(id: 11, name: 'Tanvir Textiles'),
  ],
);

/// Serves [groups] page by page and records what it was asked. The search is
/// recorded, not applied: the tests are about what the app sends.
class FakeCompanyGroupRepository extends Fake
    implements CompanyGroupRepository {
  List<CompanyGroupModel> groups;
  CompanyGroupDetailModel details;

  FakeCompanyGroupRepository({
    List<CompanyGroupModel>? groups,
    CompanyGroupDetailModel? details,
  }) : groups = groups ?? defaultCompanyGroups(),
       details = details ?? defaultDetails();

  /// One map per `fetchCompanyGroups` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<CompanyGroupFormData> created = [];
  final List<({int id, CompanyGroupFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? detailsError;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<CompanyGroupListResponseModel>> pending = [];

  CompanyGroupListResponseModel page(int page, int pageSize) {
    final totalPages = groups.isEmpty ? 1 : (groups.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= groups.length
        ? <CompanyGroupModel>[]
        : groups.skip(start).take(pageSize).toList();
    return CompanyGroupListResponseModel(
      count: groups.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<CompanyGroupListResponseModel> fetchCompanyGroups({
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({'search': search, 'page': page, 'page_size': pageSize});
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<CompanyGroupListResponseModel>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<CompanyGroupDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return details;
  }

  @override
  Future<CompanyGroupDetailModel> createCompanyGroup(
    CompanyGroupFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return companyGroupDetails(id: 100 + created.length, name: data.name);
  }

  @override
  Future<CompanyGroupDetailModel> updateCompanyGroup(
    int pk,
    CompanyGroupFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    details = companyGroupDetails(
      id: pk,
      name: data.name,
      description: data.description,
      website: data.website,
      foundedDate: data.foundedDate,
      country: data.headquartersCountry,
      city: data.headquartersCity,
      companies: details.companies,
    );
    return details;
  }

  @override
  Future<void> deleteCompanyGroup(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    groups = groups.where((g) => g.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyGroupHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'CompanyGroup',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyGroupHistoryByIdData.fromJson,
    );
  }
}

/// A bundle that fails its first [failures] reads and then serves [fallback]
/// (no caching of its own), counting every read, for the geo-data tests.
class FailingAssetBundle extends AssetBundle {
  int reads = 0;
  int failures;
  final AssetBundle fallback;

  FailingAssetBundle({required this.fallback, this.failures = 1});

  @override
  Future<ByteData> load(String key) async {
    reads++;
    if (failures > 0) {
      failures--;
      throw FlutterError('Unable to load asset: $key');
    }
    return fallback.load(key);
  }
}
