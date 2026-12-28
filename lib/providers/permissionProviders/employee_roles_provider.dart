
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The roles one person holds. Ticking and unticking is staged and applied
/// together.
class EmployeeRolesProvider extends SafeChangeNotifier {
  final EmployeePermissionRepository _repository;
  final String userId;

  EmployeeRolesProvider({
    required EmployeePermissionRepository repository,
    required this.userId,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<RoleModel> _roles = const [];
  Set<int> _original = {};
  Set<int> _selected = {};
  String _search = '';
  bool _submitting = false;

  DataUiStatus get status => _status;
  String? get error => _error;
  bool get isSubmitting => _submitting;
  String get search => _search;

  int get heldCount => _original.length;
  bool isSelected(int id) => _selected.contains(id);

  List<RoleModel> get toAdd => [
    for (final r in _roles)
      if (_selected.contains(r.id) && !_original.contains(r.id)) r,
  ];
  List<RoleModel> get toRemove => [
    for (final r in _roles)
      if (!_selected.contains(r.id) && _original.contains(r.id)) r,
  ];
  int get changeCount => toAdd.length + toRemove.length;

  /// Held roles first, then the rest, narrowed by the search.
  List<RoleModel> get visible {
    final term = _search.trim().toLowerCase();
    final matching = _roles.where(
      (r) =>
          term.isEmpty ||
          r.name.toLowerCase().contains(term) ||
          r.description.toLowerCase().contains(term),
    );
    return [
      ...matching.where((r) => _original.contains(r.id)),
      ...matching.where((r) => !_original.contains(r.id)),
    ];
  }

  Future<void> load() async {
    if (_status == DataUiStatus.loading) return;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final results = await Future.wait<Object?>([
        _repository.fetchRoles(),
        _repository.fetchEmployee(userId),
      ]);
      // Keep what is staged across a refresh.
      final added = _selected.difference(_original);
      final removed = _original.difference(_selected);
      _roles = results[0] as List<RoleModel>;
      _original = {...?(results[1] as DirectoryEmployee?)?.roleIds};
      _selected = {..._original, ...added}..removeAll(removed);
      _status = _roles.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load roles';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  void setSearch(String value) {
    if (value == _search) return;
    _search = value;
    _notify();
  }

  void toggle(int roleId) {
    if (!_selected.remove(roleId)) _selected.add(roleId);
    _notify();
  }

  void discard() {
    _selected = {..._original};
    _notify();
  }

  Future<bool> apply() async {
    if (changeCount == 0 || _submitting) return false;
    final add = [for (final r in toAdd) r.id];
    final remove = [for (final r in toRemove) r.id];
    _submitting = true;
    _notify();
    var success = false;
    try {
      final failures = await _repository.changeRoles(
        [userId],
        add: add,
        remove: remove,
      );
      success = failures.isEmpty;
      CustomToast.showToast(
        success ? 'Roles updated' : failures.first.error,
        type: success ? ToastType.success : ToastType.error,
      );
      _selected = {..._original};
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update roles',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    // Reload either way, so the ticks show what the server holds.
    _submitting = false;
    await load();
    return success;
  }
}
