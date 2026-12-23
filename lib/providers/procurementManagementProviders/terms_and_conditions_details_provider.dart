import '../../models/permission_models.dart';
import '../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class TermsAndConditionsDetailsProvider extends ErpFeatureProvider {
  final String id;

  TermsAndConditionsDetailsProvider({
    required TermsAndConditionsRepository repository,
    required this.id,
  }) : super(repository);

  @override
  TermsAndConditionsRepository get repository =>
      super.repository as TermsAndConditionsRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.termsAndConditions, action),
  ];

  bool _may(String action) => can(PermissionFeature.termsAndConditions, action);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  TermsRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the Terms & Conditions');
    }
    notifyListeners();
  }

  Future<bool> update(TermsDraft draft) async {
    final saved = await save(
      () => repository.update(id, draft),
      done: 'Terms & Conditions updated successfully',
      failed: 'Failed to update the Terms & Conditions',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteTerms(id),
    done: 'Terms & Conditions deleted',
    failed: 'Failed to delete the Terms & Conditions',
  );
}
