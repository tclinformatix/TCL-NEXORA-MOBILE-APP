
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Who holds one role. Ticking and unticking is staged and applied together.
class RoleMembersProvider extends SafeChangeNotifier {
  final RoleManagementRepository _repository;
  final int roleId;

  RoleMembersProvider({
    required RoleManagementRepository repository,
    required this.roleId,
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
  List<DirectoryEmployee> _employees = const [];
  Set<String> _original = {};
  Set<String> _selected = {};
  String _search = '';
  bool _membersOnly = false;
  bool _submitting = false;

  DataUiStatus get status => _status;
  String? get error => _error;
  bool get isSubmitting => _submitting;
  bool get membersOnly => _membersOnly;
  String get search => _search;

  int get memberCount => _original.length;
  int get selectedCount => _selected.length;

  bool isSelected(String id) => _selected.contains(id);

  List<DirectoryEmployee> get _added => [
    for (final e in _employees)
      if (_selected.contains(e.id) && !_original.contains(e.id)) e,
  ];
  List<DirectoryEmployee> get _removed => [
    for (final e in _employees)
      if (!_selected.contains(e.id) && _original.contains(e.id)) e,
  ];

  List<DirectoryEmployee> get toAdd => _added;
  List<DirectoryEmployee> get toRemove => _removed;
  int get changeCount => _added.length + _removed.length;

  /// Current members first, then everyone else, narrowed by the search and the
  /// "members only" switch.
  List<DirectoryEmployee> get visible {
    final term = _search.trim().toLowerCase();
    final members = <DirectoryEmployee>[];
    final others = <DirectoryEmployee>[];
    for (final employee in _employees) {
      if (term.isNotEmpty && !employee.matches(term)) continue;
      if (_original.contains(employee.id)) {
        members.add(employee);
      } else if (!_membersOnly || _selected.contains(employee.id)) {
        others.add(employee);
      }
    }
    return [...members, ...others];
  }

  Future<void> load() async {
    if (_status == DataUiStatus.loading) return;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();

    try {
      final employees = await _repository.fetchDirectory();
      // Keep what is staged across a refresh.
      final added = _selected.difference(_original);
      final removed = _original.difference(_selected);
      _employees = employees;
      _original = {
        for (final e in employees)
          if (e.roleIds.contains(roleId)) e.id,
      };
      _selected = {..._original, ...added}..removeAll(removed);
      _status = employees.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load members';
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

  void setMembersOnly(bool value) {
    if (value == _membersOnly) return;
    _membersOnly = value;
    _notify();
  }

  void toggle(DirectoryEmployee employee) {
    if (!_selected.remove(employee.id)) {
      if (!employee.hasLogin) return;
      _selected.add(employee.id);
    }
    _notify();
  }

  /// Whether every listed employee who can hold the role is ticked.
  bool get allVisibleSelected {
    final eligible = visible.where((e) => e.hasLogin).toList();
    return eligible.isNotEmpty &&
        eligible.every((e) => _selected.contains(e.id));
  }

  void toggleAllVisible() {
    final eligible = [
      for (final e in visible)
        if (e.hasLogin) e.id,
    ];
    if (allVisibleSelected) {
      _selected.removeAll(eligible);
    } else {
      _selected.addAll(eligible);
    }
    _notify();
  }

  void discard() {
    _selected = {..._original};
    _notify();
  }

  /// Adds and removes in two calls. Returns who the server could not change
  /// (the rest did change), or null when a call failed.
  Future<List<MembershipFailure>?> apply() async {
    if (changeCount == 0 || _submitting) return null;
    final add = [for (final e in _added) e.id];
    final remove = [for (final e in _removed) e.id];
    _submitting = true;
    _notify();
    List<MembershipFailure>? failures;
    try {
      failures = [
        if (add.isNotEmpty)
          ...await _repository.changeMembers(roleId, add, add: true),
        if (remove.isNotEmpty)
          ...await _repository.changeMembers(roleId, remove, add: false),
      ];
      CustomToast.showToast(
        failures.isEmpty
            ? 'Role membership updated'
            : '${failures.length} could not be updated',
        type: failures.isEmpty ? ToastType.success : ToastType.warning,
      );
      _selected = {..._original};
    } on ApiException catch (e) {
      failures = null;
      CustomToast.showToast(
        e.message ?? 'Failed to update membership',
        type: ToastType.error,
      );
    } catch (_) {
      failures = null;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    // Reload either way: the additions may have landed before a failure.
    _submitting = false;
    await load();
    return failures;
  }
}
