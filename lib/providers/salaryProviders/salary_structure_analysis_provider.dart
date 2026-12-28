
import '../../models/salary/salary_structure_models.dart';
import '../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The read-only what-if tools of a salary structure — the company summary
/// behind the analytics sheet, a structure's breakdown (with a simulated
/// salary), its validation and the side-by-side comparison.
///
/// Owned by the sheet that shows them (created with it, gone with it), because
/// the list and the details page both open these and nothing here has to
/// outlive the sheet. Each tool has its own status and error, and a response
/// that lands after a newer request for the same tool is discarded.
class SalaryStructureAnalysisProvider extends SafeChangeNotifier {
  final SalaryStructureRepository _repository;

  SalaryStructureAnalysisProvider({
    required SalaryStructureRepository repository,
  }) : _repository = repository;

  // ── Summary ───────────────────────────────────────────────────────────────

  DataUiStatus _summaryStatus = DataUiStatus.initial;
  String? _summaryError;
  SalaryStructureSummary? _summary;
  int _summaryToken = 0;

  DataUiStatus get summaryStatus => _summaryStatus;
  String? get summaryError => _summaryError;
  SalaryStructureSummary? get summary => _summary;

  /// Every structure of [companyId], inactive ones included.
  Future<void> fetchSummary(int companyId) async {
    final token = ++_summaryToken;
    _summaryStatus = DataUiStatus.loading;
    _summaryError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchSummary(companyId: companyId);
      if (token != _summaryToken) return;
      _summary = result;
      _summaryStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _summaryToken) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError = e.message ?? 'Failed to load the summary';
    } catch (_) {
      if (token != _summaryToken) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError = _networkError;
    }
    notifyListeners();
  }

  // ── Breakdown ─────────────────────────────────────────────────────────────

  DataUiStatus _breakdownStatus = DataUiStatus.initial;
  String? _breakdownError;
  SalaryStructureBreakdownResponse? _breakdown;
  int _breakdownToken = 0;

  DataUiStatus get breakdownStatus => _breakdownStatus;
  String? get breakdownError => _breakdownError;
  SalaryStructureBreakdownResponse? get breakdown => _breakdown;

  /// The structure's breakdown on its own pay, or — with [baseSalary] /
  /// [hourlyRate] (one of them, never both) — on a simulated salary.
  Future<void> fetchBreakdown(
    int structureId, {
    String? baseSalary,
    String? hourlyRate,
  }) async {
    final token = ++_breakdownToken;
    _breakdownStatus = DataUiStatus.loading;
    _breakdownError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBreakdown(
        structureId,
        baseSalary: baseSalary,
        hourlyRate: hourlyRate,
      );
      if (token != _breakdownToken) return;
      _breakdown = result;
      _breakdownStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _breakdownToken) return;
      _breakdownStatus = DataUiStatus.error;
      _breakdownError = e.message ?? 'Failed to calculate the breakdown';
    } catch (_) {
      if (token != _breakdownToken) return;
      _breakdownStatus = DataUiStatus.error;
      _breakdownError = _networkError;
    }
    notifyListeners();
  }

  // ── Validation ────────────────────────────────────────────────────────────

  DataUiStatus _validationStatus = DataUiStatus.initial;
  String? _validationError;
  SalaryStructureValidation? _validation;
  int _validationToken = 0;

  DataUiStatus get validationStatus => _validationStatus;
  String? get validationError => _validationError;
  SalaryStructureValidation? get validation => _validation;

  Future<void> validate(int structureId) async {
    final token = ++_validationToken;
    _validationStatus = DataUiStatus.loading;
    _validationError = null;
    notifyListeners();

    try {
      final result = await _repository.validateStructure(structureId);
      if (token != _validationToken) return;
      _validation = result;
      _validationStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _validationToken) return;
      _validationStatus = DataUiStatus.error;
      _validationError = e.message ?? 'Failed to validate the structure';
    } catch (_) {
      if (token != _validationToken) return;
      _validationStatus = DataUiStatus.error;
      _validationError = _networkError;
    }
    notifyListeners();
  }

  // ── Compare ───────────────────────────────────────────────────────────────

  /// The backend compares between two and this many structures at once (the
  /// web caps it the same way).
  static const int maxCompared = 4;

  DataUiStatus _compareStatus = DataUiStatus.initial;
  String? _compareError;
  SalaryStructureComparison? _comparison;
  int _compareToken = 0;

  DataUiStatus get compareStatus => _compareStatus;
  String? get compareError => _compareError;
  SalaryStructureComparison? get comparison => _comparison;

  /// Compares [structureIds] (two to [maxCompared]); a [baseSalary] prices them
  /// all on one salary instead of each one's own.
  Future<void> compare(List<int> structureIds, {String? baseSalary}) async {
    final token = ++_compareToken;
    _compareStatus = DataUiStatus.loading;
    _compareError = null;
    notifyListeners();

    try {
      final result = await _repository.compareStructures(
        structureIds: structureIds,
        baseSalary: baseSalary,
      );
      if (token != _compareToken) return;
      _comparison = result;
      _compareStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _compareToken) return;
      _compareStatus = DataUiStatus.error;
      _compareError = e.message ?? 'Failed to compare the structures';
    } catch (_) {
      if (token != _compareToken) return;
      _compareStatus = DataUiStatus.error;
      _compareError = _networkError;
    }
    notifyListeners();
  }

  /// Forgets the last comparison (the selection changed to fewer than two).
  void clearComparison() {
    _compareToken++;
    _comparison = null;
    _compareError = null;
    _compareStatus = DataUiStatus.initial;
    notifyListeners();
  }
}
