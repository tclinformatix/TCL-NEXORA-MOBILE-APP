import 'package:material_ui/material_ui.dart';

import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollChequeLeaf;
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../safe_change_notifier.dart';

/// Where the pickers' lists come from. ERP owns the accounts and both modules
/// proxy them from their own routes (`salary-advances/erp-bank-accounts/`,
/// `loan/erp-bank-accounts/`, …) with the same answers, so the salary advance
/// and the loan repository both implement this and share the mixin below.
abstract interface class ErpDisbursementLookups {
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  });

  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  });

  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  });

  /// The free pages of one cheque book, in page order.
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  });
}

/// The ERP account pickers every disbursement form needs (bank accounts, cash
/// accounts, cheque books) — shared by the list provider's bulk disburse and
/// the details provider's single disburse so the two modals read the same state
/// through `SalaryAdvancePaymentSection`, and by salary advances and loans.
///
/// Each picker is fetched when its dropdown is opened, independently of the
/// others — none of these endpoints support search or pagination, so the
/// dropdowns filter the loaded list locally.
mixin SalaryAdvanceErpPickersMixin on ChangeNotifier {
  ErpDisbursementLookups get erpRepository;

  DataUiStatus _erpBankAccountsStatus = DataUiStatus.initial;
  String? _erpBankAccountsError;
  List<SalaryAdvanceErpBankAccountModel> _erpBankAccounts = const [];

  DataUiStatus _erpCashAccountsStatus = DataUiStatus.initial;
  String? _erpCashAccountsError;
  List<SalaryAdvanceErpCashAccountModel> _erpCashAccounts = const [];

  DataUiStatus _erpChequeBooksStatus = DataUiStatus.initial;
  String? _erpChequeBooksError;
  List<SalaryAdvanceErpChequeBookModel> _erpChequeBooks = const [];
  int _erpChequeBooksRequestId = 0;

  DataUiStatus get erpBankAccountsStatus => _erpBankAccountsStatus;
  String? get erpBankAccountsError => _erpBankAccountsError;
  List<SalaryAdvanceErpBankAccountModel> get erpBankAccounts =>
      _erpBankAccounts;

  DataUiStatus get erpCashAccountsStatus => _erpCashAccountsStatus;
  String? get erpCashAccountsError => _erpCashAccountsError;
  List<SalaryAdvanceErpCashAccountModel> get erpCashAccounts =>
      _erpCashAccounts;

  DataUiStatus get erpChequeBooksStatus => _erpChequeBooksStatus;
  String? get erpChequeBooksError => _erpChequeBooksError;
  List<SalaryAdvanceErpChequeBookModel> get erpChequeBooks => _erpChequeBooks;

  Future<void> loadErpBankAccounts({required int companyId}) async {
    if (_erpBankAccountsStatus == DataUiStatus.loading) return;
    _erpBankAccountsStatus = DataUiStatus.loading;
    _erpBankAccountsError = null;
    notifyListeners();

    try {
      _erpBankAccounts = await erpRepository.fetchErpBankAccounts(
        companyId: companyId,
      );
      _erpBankAccountsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _erpBankAccountsStatus = DataUiStatus.error;
      _erpBankAccountsError = e.message ?? 'Failed to load bank accounts';
    } catch (_) {
      _erpBankAccountsStatus = DataUiStatus.error;
      _erpBankAccountsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> loadErpCashAccounts({required int companyId}) async {
    if (_erpCashAccountsStatus == DataUiStatus.loading) return;
    _erpCashAccountsStatus = DataUiStatus.loading;
    _erpCashAccountsError = null;
    notifyListeners();

    try {
      _erpCashAccounts = await erpRepository.fetchErpCashAccounts(
        companyId: companyId,
      );
      _erpCashAccountsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _erpCashAccountsStatus = DataUiStatus.error;
      _erpCashAccountsError = e.message ?? 'Failed to load cash accounts';
    } catch (_) {
      _erpCashAccountsStatus = DataUiStatus.error;
      _erpCashAccountsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Cheque books of [bankAccountId] when one is chosen, otherwise of every
  /// bank account. A later call (or [clearErpChequeBooks]) supersedes any
  /// request still in flight, so a slow response for a previously-picked bank
  /// account can't overwrite the current list.
  Future<void> loadErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async {
    final requestId = ++_erpChequeBooksRequestId;
    _erpChequeBooksStatus = DataUiStatus.loading;
    _erpChequeBooksError = null;
    notifyListeners();

    try {
      final books = await erpRepository.fetchErpChequeBooks(
        companyId: companyId,
        bankAccountId: bankAccountId,
      );
      if (requestId != _erpChequeBooksRequestId) return;
      _erpChequeBooks = books;
      _erpChequeBooksStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (requestId != _erpChequeBooksRequestId) return;
      _erpChequeBooksStatus = DataUiStatus.error;
      _erpChequeBooksError = e.message ?? 'Failed to load cheque books';
    } catch (_) {
      if (requestId != _erpChequeBooksRequestId) return;
      _erpChequeBooksStatus = DataUiStatus.error;
      _erpChequeBooksError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  void clearErpChequeBooks() {
    _erpChequeBooksRequestId++;
    _erpChequeBooksStatus = DataUiStatus.initial;
    _erpChequeBooksError = null;
    _erpChequeBooks = const [];
    notifyListeners();
  }

  /// Clears every picker without notifying — for the owning provider's own
  /// reset, which notifies once itself.
  void resetErpPickers() {
    _erpBankAccountsStatus = DataUiStatus.initial;
    _erpBankAccountsError = null;
    _erpBankAccounts = const [];
    _erpCashAccountsStatus = DataUiStatus.initial;
    _erpCashAccountsError = null;
    _erpCashAccounts = const [];
    _erpChequeBooksRequestId++;
    _erpChequeBooksStatus = DataUiStatus.initial;
    _erpChequeBooksError = null;
    _erpChequeBooks = const [];
  }
}

/// The pickers on their own, for a disbursement sheet opened by a screen whose
/// provider does not carry them (the emergency advances' bulk disburse).
class SalaryAdvanceErpPickers extends SafeChangeNotifier
    with SalaryAdvanceErpPickersMixin {
  @override
  final ErpDisbursementLookups erpRepository;

  SalaryAdvanceErpPickers(this.erpRepository);
}
