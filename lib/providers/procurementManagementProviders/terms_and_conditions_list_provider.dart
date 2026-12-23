import '../../models/permission_models.dart';
import '../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'terms_and_conditions_options.dart';

class TermsAndConditionsListProvider extends ErpPagedListProvider<TermsRow> {
  TermsAndConditionsListProvider(TermsAndConditionsRepository super.repository);

  @override
  TermsAndConditionsRepository get repository =>
      super.repository as TermsAndConditionsRepository;

  /// The list has no dropdown of its own: its one filter is a fixed choice.
  @override
  late final TermsOptions options = TermsOptions(repository);

  static const activeFilter = 'is_active';

  /// What the status filter offers, as the server reads it.
  static const activeChoices = {'true': 'Active', 'false': 'Inactive'};

  @override
  String get utilsEndpoint => ApiEndpoints.termsUtils;

  @override
  String get listFailure => 'Failed to load terms & conditions';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.termsAndConditions, action),
  ];

  bool _may(String action) => can(PermissionFeature.termsAndConditions, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  /// Nothing to load: the suppliers are the form's to fetch.
  @override
  Future<void> loadOptions() async {}

  @override
  Object idOf(TermsRow row) => row.id;

  @override
  Future<ErpPage<TermsRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchTerms(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  /// Makes a template; the new record, or null when the server refused (it is
  /// said so).
  Future<TermsRecord?> create(TermsDraft draft) async {
    TermsRecord? created;
    final saved = await save(
      () async => created = await repository.create(
        companyId: companyId!,
        draft: draft,
      ),
      done: 'Terms & Conditions created successfully',
      failed: 'Failed to create Terms & Conditions',
    );
    if (saved) await fetch(silent: true);
    return created;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteTerms(id),
      done: 'Terms & Conditions deleted',
      failed: 'Failed to delete the Terms & Conditions',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }
}
