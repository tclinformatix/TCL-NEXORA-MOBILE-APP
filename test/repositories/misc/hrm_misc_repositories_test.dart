import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/investmentManagement/investment_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/repositories/investmentManagementRepositories/employee_investment_repository.dart';
import 'package:nexora/repositories/investmentManagementRepositories/investment_repository_base.dart';
import 'package:nexora/repositories/investmentManagementRepositories/my_investment_repository.dart';
import 'package:nexora/repositories/permissionRepositories/default_permission_repository.dart';
import 'package:nexora/repositories/permissionRepositories/employee_permission_repository.dart';
import 'package:nexora/repositories/permissionRepositories/role_management_repository.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/repositories/profile_repository.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

const _grant = (feature: 'payroll', action: 'view');

/// One permission check as the server answers it.
const _checkResult = {
  'feature': 'payroll',
  'action': 'view',
  'has_permission': true,
  'company_id': '3',
  'details': {
    'source': 'role',
    'role_name': 'HR',
    'permission_name': 'payroll.view',
    'reason': 'granted',
  },
};

final _investment = InvestmentFormData(
  employeeId: 'E1',
  fiscalYear: '2026-2027',
  investmentType: 'DPS',
  amount: 5000,
  investmentDate: DateTime(2026, 7, 1),
);

List<ApiCase<R>> _investmentShared<R extends InvestmentRepositoryBase>(
  InvestmentEndpoints e,
) => [
  ApiCase<R>(
    'fetchStaticUtils',
    (r) => r.fetchStaticUtils(),
    method: 'GET',
    path: e.utils,
    query: {'static': 'true'},
  ),
  ApiCase<R>(
    'fetchInvestments',
    (r) => r.fetchInvestments(
      companyId: 3,
      fiscalYear: '2026-2027',
      status: 'DRAFT',
    ),
    method: 'GET',
    path: e.fetch,
    query: {'company_id': '3', 'fiscal_year': '2026-2027', 'status': 'DRAFT'},
    ok: emptyPage,
  ),
  ApiCase<R>(
    'fetchDetail',
    (r) => r.fetchDetail(4),
    method: 'GET',
    path: e.detail('4'),
  ),
  ApiCase<R>(
    'createInvestment',
    (r) => r.createInvestment(_investment),
    method: 'POST',
    path: e.create,
    body: contains('DPS'),
  ),
  ApiCase<R>(
    'createInvestment with a document',
    (r) => r.createInvestment(
      InvestmentFormData(
        fiscalYear: '2026-2027',
        investmentType: 'DPS',
        amount: 5000,
        investmentDate: DateTime(2026, 7, 1),
        document: tempUpload('receipt.pdf'),
      ),
    ),
    method: 'POST',
    path: e.create,
    body: contains('receipt.pdf'),
  ),
  ApiCase<R>(
    'updateInvestment',
    (r) => r.updateInvestment(4, _investment),
    method: 'PATCH',
    path: e.update('4'),
    body: contains('DPS'),
  ),
  ApiCase<R>(
    'cancelInvestment',
    (r) => r.cancelInvestment(4),
    method: 'PATCH',
    path: e.cancel('4'),
  ),
  ApiCase<R>(
    'submitInvestment',
    (r) => r.submitInvestment(4),
    method: 'POST',
    path: e.submit('4'),
  ),
];

void main() {
  group('MyInvestmentRepository', () {
    testRepository<MyInvestmentRepository>(
      (api) => MyInvestmentRepository(apiService: api),
      _investmentShared(InvestmentEndpoints.self),
    );
  });

  group('EmployeeInvestmentRepository', () {
    const e = InvestmentEndpoints.management;
    testRepository<EmployeeInvestmentRepository>(
      (api) => EmployeeInvestmentRepository(apiService: api),
      [
        ..._investmentShared(e),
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
          path: ApiEndpoints.employeeInvestmentHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('ApplicationTemplateRepository', () {
    const module = ApplicationTemplateModuleConfig.loan;
    testRepository<ApplicationTemplateRepository>(
      (api) => ApplicationTemplateRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(module),
          method: 'GET',
          path: ApiEndpoints.moduleSettingsUtils(module.settingsBaseUrl),
          ok: {'companies': <dynamic>[]},
        ),
        ApiCase(
          'fetchSettings',
          (r) => r.fetchSettings(module, companyId: 3),
          method: 'GET',
          path: ApiEndpoints.moduleSettingsFetch(module.settingsBaseUrl),
          query: {'company_id': '3'},
        ),
        ApiCase(
          'createSettings',
          (r) => r.createSettings(module, {'company': 3}),
          method: 'POST',
          path: ApiEndpoints.moduleSettingsCreate(module.settingsBaseUrl),
          body: {'company': 3},
        ),
        ApiCase(
          'updateSettings',
          (r) => r.updateSettings(module, 2, {'company': 3}),
          method: 'PATCH',
          path: ApiEndpoints.moduleSettingsUpdate(module.settingsBaseUrl, 2),
        ),
        ApiCase(
          'resetSettings',
          (r) => r.resetSettings(module, 2),
          method: 'DELETE',
          path: ApiEndpoints.moduleSettingsDelete(module.settingsBaseUrl, 2),
        ),
        ApiCase(
          'fetchTemplates',
          (r) => r.fetchTemplates(module, companyId: 3),
          method: 'GET',
          path: ApiEndpoints.applicationTemplates,
          query: {'company_id': '3'},
          ok: <dynamic>[],
        ),
        ApiCase(
          'fetchCatalogue',
          (r) => r.fetchCatalogue(module),
          method: 'GET',
          path: ApiEndpoints.applicationTemplatePlaceholders,
        ),
        ApiCase(
          'createTemplate',
          (r) => r.createTemplate({'name': 'Loan letter'}),
          method: 'POST',
          path: ApiEndpoints.applicationTemplates,
          body: {'name': 'Loan letter'},
        ),
        ApiCase(
          'updateTemplate',
          (r) => r.updateTemplate(5, {'name': 'Loan letter'}),
          method: 'PATCH',
          path: ApiEndpoints.applicationTemplateDetail(5),
        ),
        ApiCase(
          'deleteTemplate',
          (r) => r.deleteTemplate(5),
          method: 'DELETE',
          path: ApiEndpoints.applicationTemplateDetail(5),
        ),
        ApiCase(
          'setDefault',
          (r) => r.setDefault(5),
          method: 'POST',
          path: ApiEndpoints.applicationTemplateSetDefault(5),
        ),
        ApiCase(
          'duplicate',
          (r) => r.duplicate(5),
          method: 'POST',
          path: ApiEndpoints.applicationTemplateDuplicate(5),
        ),
        ApiCase(
          'previewDraft',
          (r) => r.previewDraft({'body': '{{name}}'}),
          method: 'POST',
          path: ApiEndpoints.applicationTemplatePreviewDraft,
          body: {'body': '{{name}}'},
        ),
      ],
    );
  });

  group('DefaultPermissionRepository', () {
    testRepository<DefaultPermissionRepository>(
      (api) => DefaultPermissionRepository(apiService: api),
      [
        ApiCase(
          'fetchSummary',
          (r) => r.fetchSummary(),
          method: 'GET',
          path: ApiEndpoints.defaultPermissionSummary,
        ),
        ApiCase(
          'fetchMatrix',
          (r) => r.fetchMatrix(search: 'pay'),
          method: 'GET',
          path: ApiEndpoints.defaultPermissionMatrix,
          query: {'search': 'pay'},
        ),
        ApiCase(
          'applyMatrix',
          (r) => r.applyMatrix(grants: [_grant], revokes: []),
          method: 'POST',
          path: ApiEndpoints.defaultPermissionSetMatrix,
          body: {
            'grants': [
              {'feature': 'payroll', 'action': 'view'},
            ],
            'revokes': [],
          },
        ),
        ApiCase(
          'applyToMissing',
          (r) => r.applyToMissing(reason: 'new hires'),
          method: 'POST',
          path: ApiEndpoints.defaultPermissionApply,
          body: {'missing_only': true, 'reason': 'new hires'},
        ),
        ApiCase(
          'fetchOperations',
          (r) => r.fetchOperations(page: 2),
          method: 'GET',
          path: ApiEndpoints.defaultPermissionOperations,
          query: {'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'undoOperation',
          (r) => r.undoOperation(9, force: true),
          method: 'POST',
          path: ApiEndpoints.defaultPermissionUndo(9),
          body: {'force': true},
        ),
      ],
    );
  });

  group('EmployeePermissionRepository', () {
    testRepository<EmployeePermissionRepository>(
      (api) => EmployeePermissionRepository(apiService: api),
      [
        ApiCase(
          'fetchDirectory',
          (r) => r.fetchDirectory(),
          method: 'GET',
          path: ApiEndpoints.permissionDirectory,
        ),
        ApiCase(
          'fetchEmployee',
          (r) => r.fetchEmployee('U1'),
          method: 'GET',
          path: ApiEndpoints.permissionDirectoryEntry('U1'),
        ),
        ApiCase(
          'fetchEffective',
          (r) => r.fetchEffective('U1'),
          method: 'GET',
          path: ApiEndpoints.permissionEffective('U1'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('U1'),
          method: 'GET',
          path: ApiEndpoints.userPermissionHistory('U1'),
          ok: historyOk,
        ),
        ApiCase(
          'fetchRoles',
          (r) => r.fetchRoles(),
          method: 'GET',
          path: ApiEndpoints.roleFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'changeRoles',
          (r) => r.changeRoles(['U1'], add: [2], remove: [3]),
          method: 'POST',
          path: ApiEndpoints.userRoleBulkAssign,
          body: {
            'user_ids': ['U1'],
            'add_role_ids': [2],
            'remove_role_ids': [3],
          },
        ),
        ApiCase(
          'fetchMatrix',
          (r) => r.fetchMatrix('U1', search: 'pay'),
          method: 'GET',
          path: ApiEndpoints.permissionMatrix,
          query: {'scope': 'user', 'id': 'U1', 'search': 'pay'},
        ),
        ApiCase(
          'applyMatrix',
          (r) => r.applyMatrix('U1', grants: [_grant]),
          method: 'POST',
          path: ApiEndpoints.userPermissionSetMatrix,
          body: {'user_id': 'U1'},
        ),
        ApiCase(
          'fetchScope',
          (r) => r.fetchScope('U1'),
          method: 'GET',
          path: ApiEndpoints.userScopeByUser('U1'),
        ),
        ApiCase(
          'assignScope',
          (r) => r.assignScope('U1', companyIds: [3], locationIds: [4]),
          method: 'POST',
          path: ApiEndpoints.userScopeAssign,
          body: {
            'user_id': 'U1',
            'company_ids': [3],
            'location_ids': [4],
          },
        ),
        ApiCase(
          'removeScope',
          (r) => r.removeScope('U1', companyIds: [3], locationIds: [4]),
          method: 'POST',
          path: ApiEndpoints.userScopeRemove,
          body: {'user_id': 'U1'},
        ),
      ],
    );
  });

  group('RoleManagementRepository', () {
    const form = RoleFormData(name: 'Payroll officer');
    testRepository<RoleManagementRepository>(
      (api) => RoleManagementRepository(apiService: api),
      [
        ApiCase(
          'fetchRoles',
          (r) => r.fetchRoles(page: 2, search: 'pay', status: 'active'),
          method: 'GET',
          path: ApiEndpoints.roleFetch,
          query: {'page': '2', 'search': 'pay', 'status': 'active'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchRole',
          (r) => r.fetchRole(2),
          method: 'GET',
          path: ApiEndpoints.roleFetch,
          query: {'include_inactive': 'true'},
          ok: emptyPage,
        ),
        ApiCase(
          'createRole',
          (r) => r.createRole(form),
          method: 'POST',
          path: ApiEndpoints.roleCreate,
          body: {'name': 'Payroll officer'},
        ),
        ApiCase(
          'updateRole',
          (r) => r.updateRole(2, form),
          method: 'PUT',
          path: ApiEndpoints.roleUpdate(2),
        ),
        ApiCase(
          'fetchDeleteImpact',
          (r) => r.fetchDeleteImpact(2),
          method: 'GET',
          path: ApiEndpoints.roleDeleteImpact(2),
        ),
        ApiCase(
          'deleteRole',
          (r) => r.deleteRole(2),
          method: 'DELETE',
          path: ApiEndpoints.roleDelete(2),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.roleHistoryById(2),
          ok: historyOk,
        ),
        ApiCase(
          'fetchMatrix',
          (r) => r.fetchMatrix(2),
          method: 'GET',
          path: ApiEndpoints.permissionMatrix,
          query: {'scope': 'role', 'id': '2'},
        ),
        ApiCase(
          'applyMatrix',
          (r) => r.applyMatrix(2, grants: [_grant], revokes: []),
          method: 'POST',
          path: ApiEndpoints.rolePermissionSetMatrix,
          body: {'role_id': 2},
        ),
        ApiCase(
          'fetchDirectory',
          (r) => r.fetchDirectory(),
          method: 'GET',
          path: ApiEndpoints.permissionDirectory,
        ),
        ApiCase(
          'changeMembers',
          (r) => r.changeMembers(2, ['U1'], add: false),
          method: 'POST',
          path: ApiEndpoints.userRoleBulkAssign,
          body: {
            'user_ids': ['U1'],
            'remove_role_ids': [2],
          },
        ),
        ApiCase(
          'fetchScope',
          (r) => r.fetchScope(2),
          method: 'GET',
          path: ApiEndpoints.roleScopeByRole(2),
        ),
        ApiCase(
          'assignScope',
          (r) => r.assignScope(2, companyIds: [3], locationIds: []),
          method: 'POST',
          path: ApiEndpoints.roleScopeAssign,
          body: {
            'role_id': 2,
            'company_ids': [3],
          },
        ),
        ApiCase(
          'removeScope',
          (r) => r.removeScope(2, companyIds: [3], locationIds: []),
          method: 'POST',
          path: ApiEndpoints.roleScopeRemove,
          body: {'role_id': 2},
        ),
        // Through the shared PermissionRepository base.
        ApiCase(
          'fetchScopeOptions',
          (r) => r.fetchScopeOptions(),
          method: 'GET',
          path: ApiEndpoints.permissionScopeOptions,
        ),
        ApiCase(
          'fetchOperations',
          (r) => r.fetchOperations(page: 2),
          method: 'GET',
          path: ApiEndpoints.permissionBulkOperationFetch,
          query: {'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'undoOperation',
          (r) => r.undoOperation(9),
          method: 'POST',
          path: ApiEndpoints.permissionBulkOperationUndo(9),
          body: <String, dynamic>{},
        ),
        ApiCase(
          'fetchAccessLog',
          (r) => r.fetchAccessLog(action: 'grant', actor: 'U9'),
          method: 'GET',
          path: ApiEndpoints.permissionAccessLog,
          query: {'action': 'grant', 'actor': 'U9'},
          ok: emptyPage,
        ),
      ],
    );
  });

  group('PermissionsRepository', () {
    testRepository<PermissionsRepository>(
      (api) => PermissionsRepository(apiService: api),
      [
        ApiCase(
          'fetchAllFeaturePermissions',
          (r) => r.fetchAllFeaturePermissions(userId: 'U1'),
          method: 'GET',
          path: ApiEndpoints.fetchAllFeaturePermissions,
          query: {'user_id': 'U1'},
        ),
        ApiCase(
          'checkPermission',
          (r) => r.checkPermission(
            request: PermissionCheckRequest('payroll', 'view'),
            userId: 'U1',
            companyId: '3',
          ),
          method: 'POST',
          path: ApiEndpoints.checkSpecificPermission,
          body: {'feature_name': 'payroll', 'action_name': 'view'},
          ok: _checkResult,
          expect: (v) => expect((v as PermissionResult).allowed, isTrue),
        ),
        ApiCase(
          'bulkCheckPermissions',
          (r) => r.bulkCheckPermissions(
            requests: [PermissionCheckRequest('payroll', 'view')],
            userId: 'U1',
          ),
          method: 'POST',
          path: ApiEndpoints.checkBulkPermissions,
          ok: {
            'results': [_checkResult],
          },
          expect: (v) => expect(v, hasLength(1)),
        ),
      ],
    );
  });

  group('ProfileRepository', () {
    testRepository<ProfileRepository>(
      (api) => ProfileRepository(apiService: api),
      [
        ApiCase(
          'fetchMyProfile',
          (r) => r.fetchMyProfile(),
          method: 'GET',
          path: ApiEndpoints.myProfile,
        ),
        ApiCase(
          'uploadProfilePicture',
          (r) => r.uploadProfilePicture(tempUpload('me.png')),
          method: 'PATCH',
          path: ApiEndpoints.myProfilePicture,
          body: contains('me.png'),
          ok: {'picture': 'https://cdn.test/me.png'},
          expect: (v) => expect(v, 'https://cdn.test/me.png'),
        ),
      ],
    );
  });

  group('CommonPropertiesRepository', () {
    testRepository<CommonPropertiesRepository>(
      (api) => CommonPropertiesRepository(apiService: api),
      [
        ApiCase(
          'fetchCommonProperties',
          (r) => r.fetchCommonProperties(),
          method: 'GET',
          path: ApiEndpoints.commonProperties,
        ),
      ],
    );
  });

  group('ReportCatalogueRepository', () {
    const endpoint = '/service_payroll/payroll/reports/catalogue/list/';
    testRepository<ReportCatalogueRepository>(
      (api) => ReportCatalogueRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchCatalogue',
          (r) =>
              r.fetchCatalogue(endpoint: endpoint, backend: BackendSource.hrm),
          method: 'GET',
          path: endpoint,
          backend: BackendSource.hrm,
        ),
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(
            endpoint: endpoint,
            backend: BackendSource.hrm,
            companyId: 3,
          ),
          method: 'GET',
          path: endpoint,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchPreview',
          (r) => r.fetchPreview(
            endpoint: endpoint,
            backend: BackendSource.hrm,
            companyId: 3,
            page: 2,
            pageSize: 25,
            search: 'ra',
          ),
          method: 'GET',
          path: endpoint,
          query: {
            'company_id': '3',
            'page': '2',
            'page_size': '25',
            'search': 'ra',
          },
        ),
      ],
    );
  });

  // The ERP's own report catalogues (procurement, requisition): the same
  // repository, another backend. Keeping them here puts their routes in the
  // contract snapshot.
  group('ReportCatalogueRepository on the ERP', () {
    for (final (name, catalogue, utils, preview, lookup, slug) in [
      (
        'procurement',
        ApiEndpoints.procurementReportsCatalogue,
        ApiEndpoints.procurementReportsUtils,
        ApiEndpoints.procurementReportPreview('abc-analysis'),
        ApiEndpoints.procurementReportLookup('employees'),
        'abc-analysis',
      ),
      (
        'requisition',
        ApiEndpoints.requisitionReportsCatalogue,
        ApiEndpoints.requisitionReportsUtils,
        ApiEndpoints.requisitionReportPreview('approval-status'),
        ApiEndpoints.requisitionReportLookup('employees'),
        'approval-status',
      ),
    ]) {
      testRepository<ReportCatalogueRepository>(
        (api) => ReportCatalogueRepository(
          apiService: api,
          downloadManager: _downloads(api),
        ),
        [
          ApiCase(
            '$name fetchCatalogue',
            (r) => r.fetchCatalogue(
              endpoint: catalogue,
              backend: BackendSource.erp,
            ),
            method: 'GET',
            path: catalogue,
            backend: BackendSource.erp,
          ),
          ApiCase(
            '$name fetchUtils',
            (r) => r.fetchUtils(
              endpoint: utils,
              backend: BackendSource.erp,
              companyId: 3,
            ),
            method: 'GET',
            path: utils,
            query: {'company_id': '3'},
            backend: BackendSource.erp,
          ),
          ApiCase(
            '$name fetchPreview ($slug)',
            (r) => r.fetchPreview(
              endpoint: preview,
              backend: BackendSource.erp,
              companyId: 3,
              page: 1,
              pageSize: 25,
              filters: {'status': 'APPROVED'},
            ),
            method: 'GET',
            path: preview,
            query: {
              'company_id': '3',
              'page': '1',
              'page_size': '25',
              'status': 'APPROVED',
            },
            backend: BackendSource.erp,
          ),
          ApiCase(
            '$name fetchLookup',
            (r) => r.fetchLookup(
              endpoint: lookup,
              backend: BackendSource.erp,
              companyId: 3,
              page: 2,
              search: 'ra',
            ),
            method: 'GET',
            path: lookup,
            query: {'company_id': '3', 'page': '2', 'search': 'ra'},
            backend: BackendSource.erp,
          ),
        ],
      );
    }
  });
}
