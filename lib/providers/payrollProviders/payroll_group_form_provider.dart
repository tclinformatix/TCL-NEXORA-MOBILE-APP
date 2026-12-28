
import '../../models/payroll/payroll_group_models.dart';
import '../../repositories/payrollRepositories/payroll_group_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State behind the create / edit sheet of a payroll group, owned by the sheet.
///
/// It loads the company's employees (a plain list, with the group each is in
/// now) and, for an edit, the group's members; it holds the picked set; and it
/// saves. A save that would take employees from another group is refused with
/// the conflicts: they are kept in [conflicts] for the sheet to list, and the
/// next [save] sends `move_existing` — the user has seen who moves.
class PayrollGroupFormProvider extends SafeChangeNotifier {
  final PayrollGroupRepository _repository;

  /// The group being edited; null for a new one.
  final PayrollGroupModel? initial;

  PayrollGroupFormProvider({
    required PayrollGroupRepository repository,
    int? companyId,
    this.initial,
  }) : _repository = repository,
       _companyId = initial?.companyId ?? companyId;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool get isEdit => initial != null;

  // ── Company ───────────────────────────────────────────────────────────────

  int? _companyId;
  int? get companyId => _companyId;

  /// Picks the company of a new group; the picked people belong to the old one,
  /// so they are dropped.
  Future<void> selectCompany(int? id) async {
    if (isEdit || id == _companyId) return;
    _companyId = id;
    _selected.clear();
    _conflicts = const [];
    _employees = const [];
    _employeesStatus = DataUiStatus.initial;
    notifyListeners();
    await loadEmployees();
  }

  // ── Loading ───────────────────────────────────────────────────────────────

  DataUiStatus _recordStatus = DataUiStatus.initial;
  String? _recordError;

  /// The group's current members on an edit (a new group has none to load).
  DataUiStatus get recordStatus => _recordStatus;
  String? get recordError => _recordError;

  /// The group as the server holds it, once loaded (edit only).
  PayrollGroupModel? _record;
  PayrollGroupModel? get record => _record;

  DataUiStatus _employeesStatus = DataUiStatus.initial;
  String? _employeesError;
  List<PayrollGroupEmployeeOption> _employees = const [];

  DataUiStatus get employeesStatus => _employeesStatus;
  String? get employeesError => _employeesError;
  List<PayrollGroupEmployeeOption> get employees => _employees;

  /// Everything the sheet needs: the group's members (edit) and the employees.
  Future<void> load() async {
    await Future.wait([_loadRecord(), loadEmployees()]);
  }

  Future<void> _loadRecord() async {
    final group = initial;
    if (group == null) return;
    _recordStatus = DataUiStatus.loading;
    _recordError = null;
    notifyListeners();
    try {
      _record = await _repository.fetchGroup(group.id);
      _selected
        ..clear()
        ..addAll((_record!.members ?? const []).map((m) => m.id));
      _recordStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _recordStatus = DataUiStatus.error;
      _recordError = e.message ?? 'Failed to load the payroll group';
    } catch (_) {
      _recordStatus = DataUiStatus.error;
      _recordError = _networkError;
    }
    notifyListeners();
  }

  Future<void> loadEmployees() async {
    final companyId = _companyId;
    if (companyId == null) return;
    _employeesStatus = DataUiStatus.loading;
    _employeesError = null;
    notifyListeners();
    try {
      final rows = await _repository.fetchEmployees(companyId);
      // A response for a company the user has since left is dropped.
      if (companyId != _companyId) return;
      _employees = rows;
      _employeesStatus = rows.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _employeesStatus = DataUiStatus.error;
      _employeesError = e.message ?? 'Failed to load the employees';
    } catch (_) {
      _employeesStatus = DataUiStatus.error;
      _employeesError = _networkError;
    }
    notifyListeners();
  }

  // ── Picked members ────────────────────────────────────────────────────────

  final Set<String> _selected = {};

  Set<String> get selectedIds => Set.unmodifiable(_selected);
  int get selectedCount => _selected.length;

  /// The picked people as options, in the order picked, for the dropdown's
  /// chips. A member the employee list no longer offers (somebody who has left)
  /// stays visible, so they can be seen and taken out.
  List<PayrollGroupEmployeeOption> get selectedEmployees {
    final byId = {for (final e in _employees) e.id: e};
    final members = {
      for (final m in _record?.members ?? const <PayrollGroupMember>[]) m.id: m,
    };
    return [
      for (final id in _selected)
        byId[id] ??
            PayrollGroupEmployeeOption(
              id: id,
              employeeId: members[id]?.employeeId ?? id,
              name: members[id]?.name ?? 'Employee',
            ),
    ];
  }

  /// Takes the dropdown's whole next selection.
  void setSelected(Iterable<String> ids) {
    _selected
      ..clear()
      ..addAll(ids);
    // What the user chose has changed, so the list of who moves is stale.
    _conflicts = const [];
    notifyListeners();
  }

  /// The picked people who sit in another group now (they move on save).
  int get pickedFromOtherGroups => _employees
      .where((e) => _selected.contains(e.id) && e.inAnotherGroup(initial?.id))
      .length;

  // ── Save ──────────────────────────────────────────────────────────────────

  DataUiStatus _submitStatus = DataUiStatus.initial;
  String? _submitError;
  List<PayrollGroupConflict> _conflicts = const [];

  bool get isSubmitting => _submitStatus == DataUiStatus.loading;

  /// The reason the last save was refused (nothing was saved).
  String? get submitError => _submitError;

  /// Who the last save would have taken from another group. While it is set the
  /// sheet asks, and the next [save] moves them.
  List<PayrollGroupConflict> get conflicts => _conflicts;
  bool get hasConflicts => _conflicts.isNotEmpty;

  /// Saves the group with the picked members. Returns it, or null on a refusal
  /// ([submitError], or [conflicts] when employees are in other groups).
  Future<PayrollGroupModel?> save({
    required String name,
    required String description,
    required bool isActive,
  }) async {
    final companyId = _companyId;
    if (isSubmitting || companyId == null) return null;
    _submitStatus = DataUiStatus.loading;
    _submitError = null;
    notifyListeners();

    final data = PayrollGroupFormData(
      companyId: companyId,
      name: name,
      description: description,
      isActive: isActive,
      // Sorted so the same picks always make the same request.
      employeeIds: (_selected.toList()..sort()),
      moveExisting: _conflicts.isNotEmpty,
    );
    try {
      final saved = isEdit
          ? await _repository.updateGroup(initial!.id, data)
          : await _repository.createGroup(data);
      _submitStatus = DataUiStatus.loaded;
      _conflicts = const [];
      notifyListeners();
      return saved;
    } on PayrollGroupConflictException catch (e) {
      _submitStatus = DataUiStatus.error;
      _conflicts = e.conflicts;
      _submitError = null;
    } on ApiException catch (e) {
      _submitStatus = DataUiStatus.error;
      _submitError = e.message ?? 'Failed to save the payroll group.';
    } catch (_) {
      _submitStatus = DataUiStatus.error;
      _submitError = _networkError;
    }
    notifyListeners();
    return null;
  }
}
