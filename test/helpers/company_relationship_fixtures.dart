import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_relationship_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<CompanyRelationshipCompany> defaultRelationshipCompanies = [
  CompanyRelationshipCompany(
    id: 1,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  CompanyRelationshipCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
  CompanyRelationshipCompany(id: 3, name: 'Delta Logistics', shortName: 'DLT'),
];

const List<CompanyRelationshipChoice> defaultRelationshipTypes = [
  CompanyRelationshipChoice('SUBSIDIARY', 'Subsidiary'),
  CompanyRelationshipChoice('SISTER', 'Sister Concern'),
  CompanyRelationshipChoice('PARTNER', 'Business Partner'),
  CompanyRelationshipChoice('VENDOR', 'Vendor'),
];

CompanyRelationshipListItem relationship({
  required int id,
  int fromId = 1,
  String fromName = 'Tanvir Constructions',
  int toId = 2,
  String toName = 'Apex Textiles',
  String type = 'SUBSIDIARY',
  String typeDisplay = 'Subsidiary',
  double? stake,
  DateTime? start,
  DateTime? end,
  String description = '',
  bool isActive = true,
}) => CompanyRelationshipListItem(
  id: id,
  fromCompanyId: fromId,
  fromCompanyName: fromName,
  toCompanyId: toId,
  toCompanyName: toName,
  relationshipType: type,
  relationshipTypeDisplay: typeDisplay,
  ownershipPercentage: stake,
  startDate: start,
  endDate: end,
  description: description,
  isActive: isActive,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Three relationships among companies 1, 2 and 3: a majority subsidiary, an
/// expired partnership and a vendor with notes.
List<CompanyRelationshipListItem> defaultRelationships() => [
  relationship(
    id: 3,
    stake: 51,
    start: DateTime(2020, 1, 15),
    description: 'Majority holding',
  ),
  relationship(
    id: 2,
    fromId: 3,
    fromName: 'Delta Logistics',
    toId: 1,
    toName: 'Tanvir Constructions',
    type: 'PARTNER',
    typeDisplay: 'Business Partner',
    start: DateTime(2022, 3, 1),
    end: DateTime(2023, 3, 1),
    isActive: false,
  ),
  relationship(
    id: 1,
    fromId: 1,
    fromName: 'Tanvir Constructions',
    toId: 3,
    toName: 'Delta Logistics',
    type: 'VENDOR',
    typeDisplay: 'Vendor',
  ),
];

CompanyRelationshipDetailModel relationshipDetails({
  required int id,
  int fromId = 1,
  String fromName = 'Tanvir Constructions',
  String fromShort = 'TCL',
  int toId = 2,
  String toName = 'Apex Textiles',
  String toShort = 'APX',
  String type = 'SUBSIDIARY',
  String typeDisplay = 'Subsidiary',
  double? stake,
  DateTime? start,
  DateTime? end,
  String description = '',
  bool isActive = true,
}) => CompanyRelationshipDetailModel(
  id: id,
  fromCompanyId: fromId,
  fromCompanyName: fromName,
  fromCompanyShortName: fromShort,
  toCompanyId: toId,
  toCompanyName: toName,
  toCompanyShortName: toShort,
  relationshipType: type,
  relationshipTypeDisplay: typeDisplay,
  ownershipPercentage: stake,
  startDate: start,
  endDate: end,
  description: description,
  isActive: isActive,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// The record behind relationship 3: Tanvir holds 51% of Apex.
CompanyRelationshipDetailModel defaultRelationshipDetails({int id = 3}) =>
    relationshipDetails(
      id: id,
      stake: 51,
      start: DateTime(2020, 1, 15),
      description: 'Majority holding',
    );

Map<int, CompanyHierarchy> defaultHierarchies() => {
  1: const CompanyHierarchy(
    companyId: 1,
    companyName: 'Tanvir Constructions',
    companyShortName: 'TCL',
    subsidiaries: [
      CompanyHierarchyLink(
        id: 2,
        name: 'Apex Textiles',
        ownershipPercentage: 51,
      ),
    ],
    sisters: [CompanyHierarchyLink(id: 3, name: 'Delta Logistics')],
  ),
  2: const CompanyHierarchy(
    companyId: 2,
    companyName: 'Apex Textiles',
    companyShortName: 'APX',
    parents: [
      CompanyHierarchyLink(
        id: 1,
        name: 'Tanvir Constructions',
        ownershipPercentage: 51,
      ),
    ],
  ),
  3: const CompanyHierarchy(
    companyId: 3,
    companyName: 'Delta Logistics',
    companyShortName: 'DLT',
  ),
};

/// Serves the utils, the list per company (a relationship counts for both its
/// companies), the details and the hierarchies; records what it was asked. The
/// type, validity and name filters are applied to the list so a test can see
/// results narrow.
class FakeCompanyRelationshipRepository extends Fake
    implements CompanyRelationshipRepository {
  final List<CompanyRelationshipListItem> relationships;
  final Map<int, CompanyRelationshipDetailModel> detailsById;
  final Map<int, CompanyHierarchy> hierarchies;
  List<CompanyRelationshipCompany> companies;
  List<CompanyRelationshipChoice> relationshipTypes;

  FakeCompanyRelationshipRepository({
    List<CompanyRelationshipListItem>? relationships,
    Map<int, CompanyRelationshipDetailModel>? detailsById,
    Map<int, CompanyHierarchy>? hierarchies,
    List<CompanyRelationshipCompany>? companies,
    List<CompanyRelationshipChoice>? relationshipTypes,
  }) : relationships = relationships ?? defaultRelationships(),
       detailsById = detailsById ?? {3: defaultRelationshipDetails()},
       hierarchies = hierarchies ?? defaultHierarchies(),
       companies = companies ?? defaultRelationshipCompanies,
       relationshipTypes = relationshipTypes ?? defaultRelationshipTypes;

  /// One map per `fetchRelationships` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  int utilsCalls = 0;
  final List<CompanyRelationshipFormData> created = [];
  final List<({int id, CompanyRelationshipFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> hierarchyRequests = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? hierarchyError;

  /// When true, `fetchRelationships` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<CompanyRelationshipListResponseModel>> pendingLists = [];

  CompanyRelationshipListResponseModel page(
    List<CompanyRelationshipListItem> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <CompanyRelationshipListItem>[]
        : all.skip(start).take(pageSize).toList();
    return CompanyRelationshipListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<CompanyRelationshipUtilsResponse> fetchUtils({
    bool staticData = true,
  }) async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return CompanyRelationshipUtilsResponse(
      companies: companies,
      relationshipTypes: relationshipTypes,
    );
  }

  @override
  Future<CompanyRelationshipListResponseModel> fetchRelationships({
    int? companyId,
    String? relationshipType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'relationship_type': relationshipType,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <CompanyRelationshipListItem>[
      for (final item in relationships)
        if ((companyId == null ||
                item.fromCompanyId == companyId ||
                item.toCompanyId == companyId) &&
            (relationshipType == null ||
                item.relationshipType == relationshipType) &&
            (isActive == null || item.isActive == isActive) &&
            (search == null ||
                item.fromCompanyName.toLowerCase().contains(
                  search.toLowerCase(),
                ) ||
                item.toCompanyName.toLowerCase().contains(
                  search.toLowerCase(),
                )))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<CompanyRelationshipListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<CompanyRelationshipDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ?? relationshipDetails(id: pk);
  }

  @override
  Future<CompanyHierarchy> fetchHierarchy(int companyId) async {
    hierarchyRequests.add(companyId);
    final error = hierarchyError;
    if (error != null) throw error;
    return hierarchies[companyId] ??
        CompanyHierarchy(
          companyId: companyId,
          companyName: 'Company $companyId',
        );
  }

  @override
  Future<CompanyRelationshipDetailModel> createRelationship(
    CompanyRelationshipFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return relationshipDetails(id: 100 + created.length);
  }

  @override
  Future<CompanyRelationshipDetailModel> updateRelationship(
    int pk,
    CompanyRelationshipFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk] ?? relationshipDetails(id: pk);
    detailsById[pk] = relationshipDetails(
      id: pk,
      fromId: previous.fromCompanyId,
      fromName: previous.fromCompanyName,
      fromShort: previous.fromCompanyShortName,
      toId: previous.toCompanyId,
      toName: previous.toCompanyName,
      toShort: previous.toCompanyShortName,
      type: data.relationshipType,
      typeDisplay: data.relationshipType,
      stake: data.ownershipPercentage,
      start: data.startDate,
      end: data.endDate,
      description: data.description,
    );
    return detailsById[pk]!;
  }

  @override
  Future<void> deleteRelationship(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'CompanyRelationship',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyRelationshipHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingRelationshipRepository extends Fake
    implements CompanyRelationshipRepository {
  @override
  Future<CompanyRelationshipUtilsResponse> fetchUtils({
    bool staticData = true,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyRelationshipListResponseModel> fetchRelationships({
    int? companyId,
    String? relationshipType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyRelationshipDetailModel> fetchDetails(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyHierarchy> fetchHierarchy(int companyId) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyRelationshipDetailModel> createRelationship(
    CompanyRelationshipFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<CompanyRelationshipDetailModel> updateRelationship(
    int pk,
    CompanyRelationshipFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteRelationship(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>>
  fetchHistoryById(int pk) => Future.error(StateError('offline'));
}
