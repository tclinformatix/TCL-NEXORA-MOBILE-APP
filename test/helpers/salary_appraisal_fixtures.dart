import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import 'package:nexora/models/salaryAppraisal/salary_appraisal_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import 'package:nexora/utils/api_exception.dart';

import 'salary_structure_fixtures.dart' show emptyHistory;

const List<Map<String, dynamic>> _companies = [
  {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 2, 'name': 'Tanvir Steel', 'short_name': 'TSL'},
];

SalaryTypeCompanyModel companyOne() =>
    SalaryTypeCompanyModel.fromJson(_companies.first);

Map<String, dynamic> settingJson({
  int id = 5,
  int company = 1,
  String companyName = 'Tanvir Constructions',
  String policy = '5.00',
  int date = 1,
  int month = 7,
  int skipCount = 4,
}) => {
  'id': id,
  'company': company,
  'company_name': companyName,
  'policy': policy,
  'date': date,
  'month': month,
  'skip_employees_count': skipCount,
};

List<SalaryAppraisalSettingModel> defaultSettings() => [
  SalaryAppraisalSettingModel.fromJson(settingJson()),
];

Map<String, dynamic> exemptedJson(String code, String name) => {
  'employee_id': code,
  'employee_full_name': name,
};

SalaryAppraisalSettingDetailModel settingDetail({
  int id = 5,
  List<SalaryAppraisalExemptedEmployee>? exempted,
}) {
  final list =
      exempted ??
      [
        for (final e in const [
          ('TCL001', 'Amina Rahman'),
          ('TCL002', 'Bilal Hossain'),
          ('TCL003', 'Chitra Das'),
          ('TCL004', 'Dipu Karim'),
        ])
          SalaryAppraisalExemptedEmployee(employeeId: e.$1, fullName: e.$2),
      ];
  return SalaryAppraisalSettingDetailModel(
    id: id,
    company: companyOne(),
    policy: 5,
    date: 1,
    month: 7,
    skipEmployees: list,
  );
}

BonusEmployeeOption employeeOption(String code, String first, String last) =>
    BonusEmployeeOption(
      employeeId: code,
      firstName: first,
      middleName: '',
      lastName: last,
      departmentName: 'Civil',
      designationName: 'Engineer',
    );

List<BonusEmployeeOption> companyEmployees() => [
  employeeOption('TCL001', 'Amina', 'Rahman'),
  employeeOption('TCL002', 'Bilal', 'Hossain'),
  employeeOption('TCL005', 'Eshita', 'Roy'),
  employeeOption('TCL006', 'Farid', 'Ahmed'),
];

/// An in-memory `company-salary-appraisal-settings/` API.
class FakeSalaryAppraisalSettingRepository extends Fake
    implements SalaryAppraisalSettingRepository {
  List<SalaryAppraisalSettingModel> settings;
  SalaryAppraisalSettingDetailModel detail;
  List<BonusEmployeeOption> employees;

  FakeSalaryAppraisalSettingRepository({
    List<SalaryAppraisalSettingModel>? settings,
    SalaryAppraisalSettingDetailModel? detail,
    List<BonusEmployeeOption>? employees,
  }) : settings = settings ?? defaultSettings(),
       detail = detail ?? settingDetail(),
       employees = employees ?? companyEmployees();

  final List<int> listCompanyQueries = [];
  final List<({int companyId, String? search})> employeeQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? detailsError;

  @override
  Future<List<SalaryTypeCompanyModel>> fetchCompanies() async => [
    for (final c in _companies) SalaryTypeCompanyModel.fromJson(c),
  ];

  @override
  Future<UtilsPaginatedList<BonusEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeQueries.add((companyId: companyId, search: search));
    final q = search?.toLowerCase();
    final results = [
      for (final e in employees)
        if (q == null ||
            e.fullName.toLowerCase().contains(q) ||
            e.employeeId.toLowerCase().contains(q))
          e,
    ];
    return UtilsPaginatedList(
      count: results.length,
      next: null,
      results: results,
    );
  }

  @override
  Future<SalaryAppraisalSettingsListResponse> fetchSettings({
    required int companyId,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listCompanyQueries.add(companyId);
    final error = listError;
    if (error != null) throw error;
    return SalaryAppraisalSettingsListResponse(
      count: settings.length,
      totalPages: 1,
      currentPage: page ?? 1,
      pageSize: pageSize,
      results: settings,
    );
  }

  @override
  Future<SalaryAppraisalSettingDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail;
  }

  @override
  Future<SalaryAppraisalSettingDetailModel> createSetting(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return settingDetail(id: 9);
  }

  @override
  Future<SalaryAppraisalSettingDetailModel> updateSetting(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    // The backend replaces the exempted list with the one sent.
    final codes = data['skip_employees'] as List<dynamic>?;
    if (codes != null) {
      final known = {for (final e in detail.skipEmployees) e.employeeId: e};
      final names = {for (final e in employees) e.employeeId: e.fullName};
      detail = SalaryAppraisalSettingDetailModel(
        id: detail.id,
        company: detail.company,
        policy: detail.policy,
        date: detail.date,
        month: detail.month,
        skipEmployees: [
          for (final code in codes.cast<String>())
            known[code] ??
                SalaryAppraisalExemptedEmployee(
                  employeeId: code,
                  fullName: names[code] ?? '',
                ),
        ],
      );
    }
    return detail;
  }

  @override
  Future<void> deleteSetting(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async => emptyHistory(pk);
}
