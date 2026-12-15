import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_location_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_location_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<CompanyLocationCompany> defaultLocationCompanies = [
  CompanyLocationCompany(id: 1, name: 'Tanvir Constructions', shortName: 'TCL'),
  CompanyLocationCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

const List<CompanyLocationChoice> defaultLocationTypes = [
  CompanyLocationChoice('SITE', 'Site'),
  CompanyLocationChoice('HQ', 'Headquarters'),
  CompanyLocationChoice('BRANCH', 'Branch Office'),
];

CompanyLocationListItem location({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Head Office',
  String shortName = '',
  String code = '',
  String type = 'HQ',
  String typeDisplay = 'Headquarters',
  String city = '',
  String country = '',
  String phone = '',
  String email = '',
  bool isActive = true,
}) => CompanyLocationListItem(
  id: id,
  name: name,
  shortName: shortName,
  locationCode: code,
  companyId: companyId,
  companyName: companyName,
  locationType: type,
  locationTypeDisplay: typeDisplay,
  city: city,
  country: country,
  phone: phone,
  email: email,
  isActive: isActive,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Company 1's three locations: a full head office, an inactive site with only
/// a country, and a bare branch.
List<CompanyLocationListItem> defaultLocations() => [
  location(
    id: 3,
    name: 'Head Office',
    shortName: 'HQ',
    code: 'TCL-HQ-001',
    city: 'Dhaka',
    country: 'BD',
    phone: '+8801700000000',
    email: 'hq@tcl.com',
  ),
  location(
    id: 2,
    name: 'Rampura Site',
    code: 'TCL-SITE-002',
    type: 'SITE',
    typeDisplay: 'Site',
    country: 'GB',
    isActive: false,
  ),
  location(
    id: 1,
    name: 'Chattogram Branch',
    code: 'TCL-BR-003',
    type: 'BRANCH',
    typeDisplay: 'Branch Office',
  ),
];

CompanyLocationDetailModel locationDetails({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Head Office',
  String shortName = '',
  String code = '',
  String prefix = '101',
  String type = 'HQ',
  String typeDisplay = 'Headquarters',
  String address1 = '',
  String address2 = '',
  String city = '',
  String state = '',
  String postal = '',
  String country = '',
  String fullAddress = '',
  String phone = '',
  String email = '',
  DateTime? openingDate,
  bool isActive = true,
}) => CompanyLocationDetailModel(
  id: id,
  name: name,
  shortName: shortName,
  locationCode: code,
  locationIdPrefix: prefix,
  companyId: companyId,
  companyName: companyName,
  locationType: type,
  locationTypeDisplay: typeDisplay,
  addressLine1: address1,
  addressLine2: address2,
  city: city,
  stateProvince: state,
  postalCode: postal,
  country: country,
  fullAddress: fullAddress,
  phone: phone,
  email: email,
  openingDate: openingDate,
  isActive: isActive,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// The record behind location 3: a full head office.
CompanyLocationDetailModel defaultLocationDetails({int id = 3}) =>
    locationDetails(
      id: id,
      name: 'Head Office',
      shortName: 'HQ',
      code: 'TCL-HQ-001',
      address1: 'Road 1, Gulshan',
      address2: 'Floor 4',
      city: 'Dhaka',
      state: 'Dhaka Division',
      postal: '1212',
      country: 'BD',
      fullAddress: 'Road 1, Gulshan, Floor 4, Dhaka, Bangladesh',
      phone: '+8801700000000',
      email: 'hq@tcl.com',
      openingDate: DateTime(2018, 4, 2),
    );

/// Serves the utils, the list per company, and the details; records what it was
/// asked. A location type filter and a name search are applied to the list so a
/// test can see results narrow.
class FakeCompanyLocationRepository extends Fake
    implements CompanyLocationRepository {
  final Map<int, List<CompanyLocationListItem>> locationsByCompany;
  final Map<int, CompanyLocationDetailModel> detailsById;
  List<CompanyLocationCompany> companies;
  List<CompanyLocationChoice> locationTypes;

  FakeCompanyLocationRepository({
    Map<int, List<CompanyLocationListItem>>? locationsByCompany,
    Map<int, CompanyLocationDetailModel>? detailsById,
    List<CompanyLocationCompany>? companies,
    List<CompanyLocationChoice>? locationTypes,
  }) : locationsByCompany =
           locationsByCompany ??
           {
             1: defaultLocations(),
             2: [
               location(
                 id: 9,
                 companyId: 2,
                 companyName: 'Apex Textiles',
                 name: 'Apex Mill',
                 type: 'FACTORY',
                 typeDisplay: 'Factory/Manufacturing',
               ),
             ],
           },
       detailsById = detailsById ?? {3: defaultLocationDetails()},
       companies = companies ?? defaultLocationCompanies,
       locationTypes = locationTypes ?? defaultLocationTypes;

  /// One map per `fetchLocations` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  int utilsCalls = 0;
  final List<CompanyLocationFormData> created = [];
  final List<({int id, CompanyLocationFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  /// When true, `fetchLocations` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<CompanyLocationListResponseModel>> pendingLists = [];

  CompanyLocationListResponseModel page(
    List<CompanyLocationListItem> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <CompanyLocationListItem>[]
        : all.skip(start).take(pageSize).toList();
    return CompanyLocationListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<CompanyLocationUtilsResponse> fetchUtils({
    bool staticData = true,
  }) async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return CompanyLocationUtilsResponse(
      companies: companies,
      locationTypes: locationTypes,
    );
  }

  @override
  Future<CompanyLocationListResponseModel> fetchLocations({
    required int companyId,
    String? locationType,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'location_type': locationType,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <CompanyLocationListItem>[
      for (final item
          in locationsByCompany[companyId] ?? const <CompanyLocationListItem>[])
        if ((locationType == null || item.locationType == locationType) &&
            (search == null ||
                item.name.toLowerCase().contains(search.toLowerCase())))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<CompanyLocationListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<CompanyLocationDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ??
        locationDetails(id: pk, name: 'Location $pk', code: 'LOC-$pk');
  }

  @override
  Future<CompanyLocationDetailModel> createLocation(
    CompanyLocationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return locationDetails(id: 100 + created.length, name: data.name);
  }

  @override
  Future<CompanyLocationDetailModel> updateLocation(
    int pk,
    CompanyLocationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk];
    detailsById[pk] = locationDetails(
      id: pk,
      companyId: data.companyId,
      companyName: previous?.companyName ?? '',
      name: data.name,
      shortName: data.shortName,
      code: previous?.locationCode ?? '',
      prefix: data.locationIdPrefix,
      type: data.locationType,
      typeDisplay: data.locationType,
      address1: data.addressLine1,
      address2: data.addressLine2,
      city: data.city,
      state: data.stateProvince,
      postal: data.postalCode,
      country: data.country,
      phone: data.phone,
      email: data.email,
      openingDate: data.openingDate,
      isActive: data.isActive,
    );
    return detailsById[pk]!;
  }

  @override
  Future<void> deleteLocation(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'CompanyLocation',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyLocationHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingLocationRepository extends Fake
    implements CompanyLocationRepository {
  @override
  Future<CompanyLocationUtilsResponse> fetchUtils({bool staticData = true}) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyLocationListResponseModel> fetchLocations({
    required int companyId,
    String? locationType,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyLocationDetailModel> fetchDetails(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyLocationDetailModel> createLocation(
    CompanyLocationFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<CompanyLocationDetailModel> updateLocation(
    int pk,
    CompanyLocationFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteLocation(int pk) => Future.error(StateError('offline'));
}
