import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/offboarding/resignation_models.dart';
import 'package:nexora/models/offboarding/termination_models.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_termination_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/my_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/offboarding_policy_repository_base.dart';
import 'package:nexora/repositories/offboardingRepositories/resignation_repository_base.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';

final _resignation = ResignationFormData(
  employeeId: 'E1',
  reason: 'RELOCATION',
  policyId: 2,
  noticeDays: 30,
  startDate: DateTime(2026, 12, 1),
);

List<ApiCase<R>> _resignationShared<R extends ResignationRepositoryBase>(
  ResignationEndpoints e,
) => [
  ApiCase<R>(
    'fetchStaticUtils',
    (r) => r.fetchStaticUtils(),
    method: 'GET',
    path: e.utils,
    query: {'static': 'true'},
  ),
  ApiCase<R>(
    'fetchPolicies',
    (r) => r.fetchPolicies(companyId: 3, search: 'std'),
    method: 'GET',
    path: e.utils,
    query: {
      'company_id': '3',
      'resignation_policy': 'true',
      'resignation_policy_search': 'std',
    },
  ),
  ApiCase<R>(
    'fetchResignations',
    (r) =>
        r.fetchResignations(companyId: 3, status: 'DRAFT', noticePeriodType: 1),
    method: 'GET',
    path: e.fetch,
    query: {'company_id': '3', 'status': 'DRAFT', 'notice_period_type': '1'},
    ok: emptyPage,
  ),
  ApiCase<R>(
    'fetchDetail',
    (r) => r.fetchDetail(4),
    method: 'GET',
    path: e.detail('4'),
  ),
  ApiCase<R>(
    'createResignation',
    (r) => r.createResignation(_resignation),
    method: 'POST',
    path: e.create,
    body: contains('RELOCATION'),
  ),
  ApiCase<R>(
    'createResignation with a letter',
    (r) => r.createResignation(
      ResignationFormData(
        reason: 'RELOCATION',
        policyId: 2,
        noticeDays: 30,
        startDate: DateTime(2026, 12, 1),
        letter: tempUpload('letter.pdf'),
      ),
    ),
    method: 'POST',
    path: e.create,
    body: allOf(contains('letter.pdf'), contains('resignation_letter')),
  ),
  ApiCase<R>(
    'updateResignation',
    (r) => r.updateResignation(4, _resignation),
    method: 'PATCH',
    path: e.update('4'),
    body: contains('RELOCATION'),
  ),
  ApiCase<R>(
    'cancelResignation',
    (r) => r.cancelResignation(4),
    method: 'PATCH',
    path: e.cancel('4'),
  ),
  ApiCase<R>(
    'submitResignation',
    (r) => r.submitResignation(4),
    method: 'POST',
    path: e.submit('4'),
  ),
];

List<ApiCase<R>> _policy<R extends OffboardingPolicyRepositoryBase>(
  OffboardingPolicyEndpoints e,
) => [
  ApiCase<R>(
    'fetchStaticUtils',
    (r) => r.fetchStaticUtils(),
    method: 'GET',
    path: e.utils,
    query: {'static': 'true'},
  ),
  ApiCase<R>(
    'fetchPolicies',
    (r) => r.fetchPolicies(companyId: 3, search: 'std'),
    method: 'GET',
    path: e.fetch,
    query: {'company_id': '3', 'search': 'std'},
    ok: emptyPage,
  ),
  ApiCase<R>(
    'fetchDetail',
    (r) => r.fetchDetail(2),
    method: 'GET',
    path: e.detail('2'),
  ),
  ApiCase<R>(
    'createPolicy',
    (r) => r.createPolicy({'name': 'Standard'}),
    method: 'POST',
    path: e.create,
    body: {'name': 'Standard'},
  ),
  ApiCase<R>(
    'updatePolicy',
    (r) => r.updatePolicy(2, {'name': 'Standard'}),
    method: 'PATCH',
    path: e.update('2'),
  ),
  ApiCase<R>(
    'deletePolicy',
    (r) => r.deletePolicy(2),
    method: 'DELETE',
    path: e.delete('2'),
  ),
  ApiCase<R>(
    'fetchHistoryById',
    (r) => r.fetchHistoryById(2),
    method: 'GET',
    path: e.historyById('2'),
    ok: historyOk,
  ),
];

void main() {
  group('MyResignationRepository', () {
    testRepository<MyResignationRepository>(
      (api) => MyResignationRepository(apiService: api),
      _resignationShared(ResignationEndpoints.self),
    );
  });

  group('EmployeeResignationRepository', () {
    const e = ResignationEndpoints.management;
    testRepository<EmployeeResignationRepository>(
      (api) => EmployeeResignationRepository(apiService: api),
      [
        ..._resignationShared(e),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, search: 'ra'),
          method: 'GET',
          path: e.utils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.employeeResignationHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('EmployeeTerminationRepository', () {
    final form = TerminationFormData(
      employeeId: 'E1',
      type: 'VOLUNTARY',
      reason: 'PERFORMANCE',
      initiatedBy: 'COMPANY',
      policyId: 2,
      startDate: DateTime(2026, 12, 1),
    );
    testRepository<EmployeeTerminationRepository>(
      (api) => EmployeeTerminationRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchPolicies',
          (r) => r.fetchPolicies(companyId: 3, search: 'std'),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationUtils,
          query: {
            'company_id': '3',
            'termination_policy': 'true',
            'termination_policy_search': 'std',
          },
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationUtils,
          query: {'company_id': '3', 'employee': 'true'},
        ),
        ApiCase(
          'fetchTerminations',
          (r) => r.fetchTerminations(
            companyId: 3,
            type: 'VOLUNTARY',
            initiatedBy: 'COMPANY',
          ),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationFetch,
          query: {
            'company_id': '3',
            'termination_type': 'VOLUNTARY',
            'initiated_by': 'COMPANY',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(6),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationDetail('6'),
        ),
        ApiCase(
          'createTermination',
          (r) => r.createTermination(form),
          method: 'POST',
          path: ApiEndpoints.employeeTerminationCreate,
          body: contains('PERFORMANCE'),
        ),
        ApiCase(
          'updateTermination',
          (r) => r.updateTermination(6, form),
          method: 'PATCH',
          path: ApiEndpoints.employeeTerminationUpdate('6'),
          body: contains('PERFORMANCE'),
        ),
        ApiCase(
          'cancelTermination',
          (r) => r.cancelTermination(6),
          method: 'PATCH',
          path: ApiEndpoints.employeeTerminationCancel('6'),
        ),
        ApiCase(
          'submitTermination',
          (r) => r.submitTermination(6),
          method: 'POST',
          path: ApiEndpoints.employeeTerminationSubmit('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(6),
          method: 'GET',
          path: ApiEndpoints.employeeTerminationHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('ResignationPolicyRepository', () {
    testRepository<ResignationPolicyRepository>(
      (api) => ResignationPolicyRepository(apiService: api),
      _policy(OffboardingPolicyEndpoints.resignation),
    );
  });

  group('TerminationPolicyRepository', () {
    testRepository<TerminationPolicyRepository>(
      (api) => TerminationPolicyRepository(apiService: api),
      _policy(OffboardingPolicyEndpoints.termination),
    );
  });
}
