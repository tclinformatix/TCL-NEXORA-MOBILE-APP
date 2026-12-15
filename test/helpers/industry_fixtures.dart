import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/industry_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/industry_repository.dart';
import 'package:nexora/utils/api_exception.dart';

/// The shape `utils/?static=true` answers: `{value: label}`.
Map<String, dynamic> industryUtilsJson() => {
  'industry_type': {
    'IT': 'Information Technology',
    'Finance': 'Finance',
    'Other': 'Other',
  },
};

IndustryModel industry({
  required int id,
  String name = 'Software Services',
  String type = 'IT',
  String description = '',
}) => IndustryModel(
  id: id,
  name: name,
  industryType: type,
  description: description,
);

/// Three industries: one with a description, two without.
List<IndustryModel> defaultIndustries() => [
  industry(
    id: 3,
    name: 'Software Services',
    type: 'IT',
    description: 'Custom software and consulting.',
  ),
  industry(id: 2, name: 'Retail Banking', type: 'Finance'),
  industry(id: 1, name: 'Miscellaneous', type: 'Other'),
];

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

/// Serves [industries] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeIndustryRepository extends Fake implements IndustryRepository {
  List<IndustryModel> industries;

  FakeIndustryRepository({List<IndustryModel>? industries})
    : industries = industries ?? defaultIndustries();

  /// One map per `fetchIndustries` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];
  int utilsCalls = 0;

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<IndustryListResponseModel>> pending = [];

  IndustryListResponseModel page(int page, int pageSize) {
    final totalPages = industries.isEmpty
        ? 1
        : (industries.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= industries.length
        ? <IndustryModel>[]
        : industries.skip(start).take(pageSize).toList();
    return IndustryListResponseModel(
      count: industries.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<IndustryUtilsResponse> fetchUtils() async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return IndustryUtilsResponse.fromJson(industryUtilsJson());
  }

  @override
  Future<IndustryListResponseModel> fetchIndustries({
    String? industryType,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'industry_type': industryType,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<IndustryListResponseModel>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<IndustryModel> createIndustry(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return industry(id: 100 + created.length);
  }

  @override
  Future<IndustryModel> updateIndustry(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return industry(id: pk);
  }

  @override
  Future<void> deleteIndustry(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    industries = industries.where((i) => i.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<IndustryHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'Industry',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: IndustryHistoryByIdData.fromJson,
    );
  }
}
