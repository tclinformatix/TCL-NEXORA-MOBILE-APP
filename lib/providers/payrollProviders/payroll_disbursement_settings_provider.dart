
import '../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../repositories/payrollRepositories/payroll_disbursement_settings_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Disbursement Defaults form, opened from the Payroll Settings screen.
///
/// Permissions are not checked here: the screen already holds them under the
/// same `payroll-settings` feature and passes the two that matter
/// (create / update) to the form.
class PayrollDisbursementSettingsProvider extends SafeChangeNotifier {
  final PayrollDisbursementSettingsRepository _repository;

  PayrollDisbursementSettingsProvider({
    required PayrollDisbursementSettingsRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  int? _companyId;

  DataUiStatus _settingsStatus = DataUiStatus.initial;
  String? _settingsError;
  PayrollDisbursementSettingsModel? _settings;
  bool _saving = false;

  // The bank advice layouts are fetched with the settings, but a failure to
  // list them is not a reason to block the rest of the form.
  String? _templatesError;
  List<PayrollBankAdviceTemplateOption> _templates = const [];

  // The ERP lists, fetched when the form opens. They come from the payroll
  // run's routes, which are gated on a different permission than the settings,
  // so a refusal is expected for some users and is shown, not fatal.
  DataUiStatus _bankAccountsStatus = DataUiStatus.initial;
  String? _bankAccountsError;
  List<SalaryAdvanceErpBankAccountModel> _bankAccounts = const [];
  DataUiStatus _cashAccountsStatus = DataUiStatus.initial;
  String? _cashAccountsError;
  List<SalaryAdvanceErpCashAccountModel> _cashAccounts = const [];

  /// Bumped per [load] (and on reset): a company switched or a form reopened
  /// while an earlier load is in flight cannot be overwritten by it.
  int _token = 0;

  int? get companyId => _companyId;
  DataUiStatus get settingsStatus => _settingsStatus;
  String? get settingsError => _settingsError;
  PayrollDisbursementSettingsModel? get settings => _settings;
  bool get saving => _saving;

  String? get templatesError => _templatesError;
  List<PayrollBankAdviceTemplateOption> get templates => _templates;

  DataUiStatus get bankAccountsStatus => _bankAccountsStatus;
  String? get bankAccountsError => _bankAccountsError;
  List<SalaryAdvanceErpBankAccountModel> get bankAccounts => _bankAccounts;
  DataUiStatus get cashAccountsStatus => _cashAccountsStatus;
  String? get cashAccountsError => _cashAccountsError;
  List<SalaryAdvanceErpCashAccountModel> get cashAccounts => _cashAccounts;

  void resetState() {
    _token++;
    _companyId = null;
    _settingsStatus = DataUiStatus.initial;
    _settingsError = null;
    _settings = null;
    _saving = false;
    _templatesError = null;
    _templates = const [];
    _bankAccountsStatus = DataUiStatus.initial;
    _bankAccountsError = null;
    _bankAccounts = const [];
    _cashAccountsStatus = DataUiStatus.initial;
    _cashAccountsError = null;
    _cashAccounts = const [];
    notifyListeners();
  }

  /// Loads the company's defaults, then the pickers' lists.
  Future<void> load(int companyId) async {
    resetState();
    _companyId = companyId;
    final token = _token;
    _settingsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final results = await Future.wait<Object?>([
        _repository.fetchSettings(companyId: companyId),
        _repository
            .fetchAdviceTemplates(companyId: companyId)
            .then<Object?>((value) => value)
            .catchError((Object e) => e),
      ]);
      if (token != _token) return;

      _settings = results[0] as PayrollDisbursementSettingsModel;
      final templates = results[1];
      if (templates is List<PayrollBankAdviceTemplateOption>) {
        _templates = templates;
      } else if (templates is ApiException) {
        _templatesError = templates.message;
      } else {
        _templatesError = 'Failed to load the bank advice layouts';
      }
      _settingsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _settingsStatus = DataUiStatus.error;
      _settingsError = e.message ?? 'Failed to load the disbursement defaults';
    } catch (_) {
      if (token != _token) return;
      _settingsStatus = DataUiStatus.error;
      _settingsError = _networkError;
    }
    notifyListeners();

    if (token == _token && _settingsStatus == DataUiStatus.loaded) {
      await Future.wait([_loadBankAccounts(token), _loadCashAccounts(token)]);
    }
  }

  Future<void> _loadBankAccounts(int token) async {
    final companyId = _companyId;
    if (companyId == null) return;
    _bankAccountsStatus = DataUiStatus.loading;
    _bankAccountsError = null;
    notifyListeners();

    try {
      final accounts = await _repository.fetchErpBankAccounts(
        companyId: companyId,
      );
      if (token != _token) return;
      _bankAccounts = accounts;
      _bankAccountsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _bankAccountsStatus = DataUiStatus.error;
      _bankAccountsError = e.message ?? 'Failed to load the bank accounts';
    } catch (_) {
      if (token != _token) return;
      _bankAccountsStatus = DataUiStatus.error;
      _bankAccountsError = _networkError;
    }
    notifyListeners();
  }

  Future<void> _loadCashAccounts(int token) async {
    final companyId = _companyId;
    if (companyId == null) return;
    _cashAccountsStatus = DataUiStatus.loading;
    _cashAccountsError = null;
    notifyListeners();

    try {
      final accounts = await _repository.fetchErpCashAccounts(
        companyId: companyId,
      );
      if (token != _token) return;
      _cashAccounts = accounts;
      _cashAccountsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      _cashAccountsStatus = DataUiStatus.error;
      _cashAccountsError = e.message ?? 'Failed to load the cash accounts';
    } catch (_) {
      if (token != _token) return;
      _cashAccountsStatus = DataUiStatus.error;
      _cashAccountsError = _networkError;
    }
    notifyListeners();
  }

  Future<void> retryBankAccounts() => _loadBankAccounts(_token);

  Future<void> retryCashAccounts() => _loadCashAccounts(_token);

  /// Creates the row, or updates the one the read handed back. [body] carries
  /// the whole form. Returns whether it saved; toasts either way.
  Future<bool> save(Map<String, dynamic> body) async {
    final companyId = _companyId;
    if (companyId == null || _saving) return false;

    _saving = true;
    notifyListeners();

    var success = false;
    try {
      _settings = await _repository.saveSettings(
        id: _settings?.id,
        body: {'company': companyId, ...body},
      );
      CustomToast.showToast(
        'Disbursement defaults saved',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save the disbursement defaults',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    _saving = false;
    notifyListeners();
    return success;
  }
}
