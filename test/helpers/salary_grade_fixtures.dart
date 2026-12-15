import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/salary_grade_models.dart';
import 'package:nexora/repositories/salaryRepositories/salary_grade_repository.dart';
import 'package:nexora/utils/api_exception.dart';

/// One grade, in the shape `fetch-all/` sends it (money as strings).
Map<String, dynamic> salaryGradeJson({
  required int id,
  String name = 'Senior Level',
  String code = 'GRADE-001',
  String min = '40000.00',
  String max = '60000.00',
  String description = '',
  bool isActive = true,
  int companyId = 7,
  String companyName = 'Tanvir Constructions',
}) => {
  'id': id,
  'company_details': {
    'id': companyId,
    'name': companyName,
    'short_name': 'TCL',
  },
  'grade_name': name,
  'grade_code': code,
  'min_salary': min,
  'max_salary': max,
  'description': description,
  'is_active': isActive,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

SalaryGradeModel salaryGrade({
  required int id,
  String name = 'Senior Level',
  String code = 'GRADE-001',
  String min = '40000.00',
  String max = '60000.00',
  String description = '',
  bool isActive = true,
}) => SalaryGradeModel.fromJson(
  salaryGradeJson(
    id: id,
    name: name,
    code: code,
    min: min,
    max: max,
    description: description,
    isActive: isActive,
  ),
);

/// Three grades: an active one with a description, a cheaper active one and an
/// inactive one.
List<SalaryGradeModel> defaultGrades() => [
  salaryGrade(
    id: 3,
    name: 'Executive',
    code: 'GRADE-EXE',
    min: '90000.00',
    max: '150000.00',
    description: 'Directors and heads of department.',
  ),
  salaryGrade(
    id: 2,
    name: 'Senior Level',
    code: 'GRADE-SEN',
    min: '40000.00',
    max: '60000.00',
  ),
  salaryGrade(
    id: 1,
    name: 'Junior Level',
    code: 'GRADE-JUN',
    min: '15000.00',
    max: '25000.00',
    isActive: false,
  ),
];

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

/// Serves [grades] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeSalaryGradeRepository extends Fake implements SalaryGradeRepository {
  List<SalaryGradeModel> grades;
  List<SalaryGradeCompanyModel> companies;

  FakeSalaryGradeRepository({
    List<SalaryGradeModel>? grades,
    this.companies = _defaultCompanies,
  }) : grades = grades ?? defaultGrades();

  static const _defaultCompanies = [
    SalaryGradeCompanyModel(
      id: 7,
      name: 'Tanvir Constructions',
      shortName: 'TCL',
    ),
    SalaryGradeCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
  ];

  /// One map per `fetchSalaryGrades` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> cloned = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / clone / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<SalaryGradesListResponseModel>> pending = [];

  SalaryGradesListResponseModel page(int page, int pageSize) {
    final totalPages = grades.isEmpty ? 1 : (grades.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= grades.length
        ? <SalaryGradeModel>[]
        : grades.skip(start).take(pageSize).toList();
    return SalaryGradesListResponseModel(
      count: grades.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<SalaryGradesUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return SalaryGradesUtilsResponse(companies: companies);
  }

  @override
  Future<SalaryGradesListResponseModel> fetchSalaryGrades({
    required int companyId,
    bool? isActive,
    String? minSalary,
    String? maxSalary,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'is_active': isActive,
      'min_salary': minSalary,
      'max_salary': maxSalary,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<SalaryGradesListResponseModel>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<SalaryGradeModel> createSalaryGrade(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return salaryGrade(id: 100 + created.length);
  }

  @override
  Future<SalaryGradeModel> updateSalaryGrade(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return salaryGrade(id: pk);
  }

  @override
  Future<SalaryGradeModel> cloneSalaryGrade(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    cloned.add(pk);
    return salaryGrade(id: 200 + cloned.length);
  }

  @override
  Future<void> deleteSalaryGrade(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    grades = grades.where((g) => g.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryGradeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'SalaryGrade',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: SalaryGradeHistoryByIdData.fromJson,
    );
  }
}
