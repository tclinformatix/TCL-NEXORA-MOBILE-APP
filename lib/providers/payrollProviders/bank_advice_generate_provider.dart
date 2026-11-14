import 'package:flutter/foundation.dart';

import '../../models/payroll/payroll_run_models.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// Raising a salary advice for part of a payroll run. Owned by the sheet.
///
/// **The candidates are the server's.** `eligible-employees/` is answered from
/// the same payroll records `generate` reads, so what is offered and what ends
/// up on the letter cannot drift apart. The clean rows arrive ticked; a
/// flagged row is shown behind a switch and one the generator refuses can
/// never be ticked.
///
/// **Selection is per employee, grouped by location** — locations are how a
/// bank wants these broken up, but the set that is sent is employee codes.
class BankAdviceGenerateProvider extends ChangeNotifier {
  final BankAdviceRepository _repository;
  final int runId;
  final int? companyId;

  BankAdviceGenerateProvider({
    required BankAdviceRepository repository,
    required this.runId,
    required this.companyId,
  }) : _repository = repository;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── Loading ───────────────────────────────────────────────────────────────

  bool _loading = false;
  BankAdviceEligibility? _eligibility;
  List<BankAdviceAccount> _accounts = const [];
  BankAdviceLayoutOptions _layouts = const BankAdviceLayoutOptions();

  bool get isLoading => _loading;
  BankAdviceEligibility? get eligibility => _eligibility;
  List<BankAdviceCandidate> get employees =>
      _eligibility?.employees ?? const [];
  List<BankAdviceAccount> get accounts => _accounts;
  List<BankAdviceLayoutOption> get layouts => _layouts.layouts;

  /// The layout a letter defaults to, to seed the form with.
  int? get defaultLayoutId => _layouts.selectedId;

  /// The configured account, to prefill the bank block from.
  BankAdviceAccount? get defaultAccount {
    for (final account in _accounts) {
      if (account.isDefault) return account;
    }
    return null;
  }

  bool get canGenerate => _eligibility?.canGenerate ?? true;
  String get refusal => _eligibility?.reason ?? '';

  /// The candidates block the form; the layouts and the bank accounts do not —
  /// the backend falls back to the built-in layout, and every bank field stays
  /// typeable when ERP is out of reach.
  Future<void> load() async {
    _loading = true;
    _notify();

    final companyId = this.companyId;
    await Future.wait([
      () async {
        try {
          final data = await _repository.fetchEligibleEmployees(runId);
          _eligibility = data;
          _selected = {
            for (final row in data.employees)
              if (row.selectable) row.employeeId,
          };
        } on ApiException catch (e) {
          _eligibility = null;
          CustomToast.showToast(
            e.message ?? "Could not load this run's employees.",
            type: ToastType.error,
          );
        } catch (_) {
          _eligibility = null;
          CustomToast.showToast(_networkError, type: ToastType.error);
        }
      }(),
      if (companyId != null)
        () async {
          try {
            _layouts = await _repository.fetchLayoutOptions(companyId);
          } catch (_) {
            CustomToast.showToast(
              'Could not load the advice layouts.',
              type: ToastType.warning,
            );
          }
        }(),
      if (companyId != null)
        () async {
          try {
            _accounts = await _repository.fetchErpBankAccounts(companyId);
          } catch (_) {
            _accounts = const [];
          }
        }(),
    ]);

    _loading = false;
    _notify();
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  Set<String> _selected = {};
  final Set<int?> _expanded = {};
  String _search = '';
  bool _showFlagged = false;

  String get search => _search;
  bool get showFlagged => _showFlagged;
  int get selectedCount => _selected.length;
  bool isSelected(String employeeId) => _selected.contains(employeeId);
  bool isExpanded(int? locationId) => _expanded.contains(locationId);

  int get flaggedCount => employees.where((e) => !e.selectable).length;
  int get selectableCount => _eligibility?.selectableCount ?? 0;

  double get selectedTotal => employees
      .where((e) => _selected.contains(e.employeeId))
      .fold(0, (sum, e) => sum + e.netSalary);

  /// The clean rows always; everybody else behind the flagged switch.
  List<BankAdviceCandidate> get visible => [
    for (final row in employees)
      if ((row.selectable || _showFlagged) && row.matches(_search)) row,
  ];

  /// The visible rows by location, in the order locations first appear.
  Map<int?, List<BankAdviceCandidate>> get byLocation {
    final buckets = <int?, List<BankAdviceCandidate>>{};
    for (final row in visible) {
      buckets.putIfAbsent(row.locationId, () => []).add(row);
    }
    return buckets;
  }

  double selectableTotalOf(int? locationId) =>
      _eligibility?.selectableTotalByLocation[locationId] ?? 0;

  void setSearch(String value) {
    _search = value;
    _notify();
  }

  void setShowFlagged(bool value) {
    _showFlagged = value;
    _notify();
  }

  void toggleExpanded(int? locationId) {
    if (!_expanded.remove(locationId)) _expanded.add(locationId);
    _notify();
  }

  void toggleEmployee(BankAdviceCandidate row) {
    if (row.isBlocked) return;
    if (!_selected.remove(row.employeeId)) _selected.add(row.employeeId);
    _notify();
  }

  /// `true` every tickable row is ticked, `false` none, `null` some.
  bool? locationState(List<BankAdviceCandidate> rows) {
    final tickable = rows.where((r) => !r.isBlocked);
    if (tickable.isEmpty) return false;
    final ticked = tickable.where((r) => _selected.contains(r.employeeId));
    if (ticked.isEmpty) return false;
    return ticked.length == tickable.length ? true : null;
  }

  int tickedIn(List<BankAdviceCandidate> rows) => rows
      .where((r) => !r.isBlocked && _selected.contains(r.employeeId))
      .length;

  int tickableIn(List<BankAdviceCandidate> rows) =>
      rows.where((r) => !r.isBlocked).length;

  /// Ticks the location's tickable rows, or clears them when all are ticked.
  void toggleLocation(List<BankAdviceCandidate> rows) {
    final tickable = rows.where((r) => !r.isBlocked).toList();
    final allOn = tickable.every((r) => _selected.contains(r.employeeId));
    for (final row in tickable) {
      if (allOn) {
        _selected.remove(row.employeeId);
      } else {
        _selected.add(row.employeeId);
      }
    }
    _notify();
  }

  /// Both act on what is on screen, and never tick a row the generator would
  /// drop anyway.
  void selectAllVisible() {
    for (final row in visible) {
      if (!row.isBlocked) _selected.add(row.employeeId);
    }
    _notify();
  }

  void deselectAllVisible() {
    for (final row in visible) {
      _selected.remove(row.employeeId);
    }
    _notify();
  }

  // ── Generate ──────────────────────────────────────────────────────────────

  bool _submitting = false;
  bool get isSubmitting => _submitting;

  /// Raises the letter from the form's [fields] and the ticked employees.
  /// Answers the new advice, or `null` with the refusal already toasted.
  Future<BankAdviceGenerated?> generate(Map<String, dynamic> fields) async {
    if (_submitting) return null;
    if ((fields['bank_name'] ?? '').toString().trim().isEmpty) {
      CustomToast.showToast(
        'Choose the ERP bank account, or name the bank this letter is '
        'addressed to.',
        type: ToastType.warning,
      );
      return null;
    }
    if (_selected.isEmpty) {
      CustomToast.showToast(
        'Choose at least one employee.',
        type: ToastType.warning,
      );
      return null;
    }

    _submitting = true;
    _notify();
    BankAdviceGenerated? advice;
    try {
      advice = await _repository.generate({
        'payroll_run_id': runId,
        'employee_ids': _selected.toList(growable: false),
        ...fields,
      });
      CustomToast.showToast(
        'Advice ${advice.referenceNo} raised.',
        type: ToastType.success,
      );
      for (final warning in advice.warnings) {
        CustomToast.showToast(warning, type: ToastType.warning);
      }
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not raise the advice.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _submitting = false;
    _notify();
    return advice;
  }
}
