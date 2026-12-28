import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_pickers.dart';
import '../common/erp_feature_provider.dart';
import '../../models/common/erp_utils_models.dart';

/// An asset as the log pages' `assets` lists send it.
ErpOption assetLogAssetOption(Map<String, dynamic> json) => ErpOption(
  id: '${json['id']}',
  label: '${json['name']} (${json['asset_code']})',
);

/// What every log page's filters and forms choose from: the assets that take
/// that kind of log.
class AssetLogOptions extends ErpOptionSource {
  AssetLogOptions(super.repository, super.endpoint, {super.companyId});

  late final assets = picker<ErpOption>('assets', assetLogAssetOption);
}

/// A log's list: the company's, paged, searched and filtered.
abstract class AssetLogListProvider<T> extends ErpPagedListProvider<T> {
  /// The permission feature, such as `asset-fuel-log`.
  final String feature;

  /// What the page calls one record, such as "fuel log".
  final String noun;

  AssetLogListProvider(
    super.repository, {
    required this.feature,
    required this.noun,
  });

  static const assetFilter = 'asset_id';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get listFailure => 'Failed to load the ${noun}s';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);
  bool get canCreate => can(feature, PermissionAction.create);
  bool get canDelete => can(feature, PermissionAction.delete);
  bool get canViewHistory => can(feature, PermissionAction.auditView);
  bool get canViewAllHistory => can(feature, PermissionAction.auditViewModel);

  Future<void> removeRecord(String id);

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => removeRecord(id),
      done: '${_sentence(noun)} deleted',
      failed: 'Failed to delete the $noun',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }
}

/// One record of a log, with what its page may do to it.
abstract class AssetLogDetailsProvider<T> extends ErpFeatureProvider {
  final String feature;
  final String noun;
  final String id;

  AssetLogDetailsProvider(
    super.repository, {
    required this.feature,
    required this.noun,
    required this.id,
  });

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);
  bool get canViewHistory => can(feature, PermissionAction.auditView);
  bool get canEdit => can(feature, PermissionAction.update);

  /// Whether the record may be deleted, as far as the page knows; the server
  /// has the last word.
  bool allowsDelete(T record) => true;

  bool get canDelete {
    final loaded = record;
    return can(feature, PermissionAction.delete) &&
        (loaded == null || allowsDelete(loaded));
  }

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  T? record;

  Future<T> loadRecord();
  Future<void> saveChanges(Map<String, dynamic> changes);
  Future<void> removeRecord();

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await loadRecord();
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the $noun');
    }
    notifyListeners();
  }

  Future<bool> update(Map<String, dynamic> changes) async {
    final saved = await save(
      () => saveChanges(changes),
      done: '${_sentence(noun)} updated',
      failed: 'Failed to update the $noun',
    );
    if (saved) await load();
    return saved;
  }

  Future<bool> delete() => save(
    removeRecord,
    done: '${_sentence(noun)} deleted',
    failed: 'Failed to delete the $noun',
  );
}

String _sentence(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// Creates a record and says so; returns its id, or null when it failed.
Future<String?> createAssetLog(
  Future<String> Function() create, {
  required String noun,
}) async {
  try {
    final id = await create();
    CustomToast.showToast(
      '${_sentence(noun)} created',
      type: ToastType.success,
    );
    return id;
  } catch (e) {
    CustomToast.showToast(
      erpErrorText(e, 'Failed to create the $noun'),
      type: ToastType.error,
    );
    return null;
  }
}
