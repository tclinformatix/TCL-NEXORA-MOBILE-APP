import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/accounting_journal_type_models.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_journal_repository.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/audit_history_models.dart';
import '../../models/journal_history_by_id_response.dart';
import '../../models/currency_model.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';

enum AccountingJournalTypeStatus { initial, loading, loaded, empty, error }

class AccountingJournalTypeProvider extends ChangeNotifier {
  final AccountingJournalRepository _repository;

  AccountingJournalTypeProvider({
    required AccountingJournalRepository repository
  }) : _repository = repository;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  AccountingJournalTypeStatus _utilsStatus = AccountingJournalTypeStatus.initial;
  AccountingJournalTypeStatus _journalListStatus = AccountingJournalTypeStatus.initial;
  AccountingJournalTypeStatus _journalHistoryStatus = AccountingJournalTypeStatus.initial;

  AccountingJournalTypeStatus _journalHistoryByIdStatus = AccountingJournalTypeStatus.initial;

  String? _utilsError;
  String? _journalsError;

  List<JournalModel> _journals = const [];

  String? _journalHistoryError;

  String? _journalHistoryByIdError;

  AuditHistoryResponse? _journalsModelHistory;

  AuditHistoryByIdResponse<JournalHistoryByIdResponse>? _journalHistoryById;

  String? _lastJournalHistoryById;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  String? _selectedCompanyUuid;

  List<CurrencyModel> _companyCurrenciesFromUtils = const [];

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  AccountingJournalTypeStatus get utilsStatus => _utilsStatus;
  AccountingJournalTypeStatus get journalsStatus => _journalListStatus;
  String? get utilsError => _utilsError;
  String? get journalsError => _journalsError;

  List<JournalModel> get journals => _journals;

  List<AccountingConfigCompanyModel> get companies => _companiesFromUtils;
  String? get selectedCompanyUuid => _selectedCompanyUuid;
  AccountingConfigCompanyModel? get selectedCompany {
    final uuid = _selectedCompanyUuid;
    if (uuid == null) return null;
    try {
      return _companiesFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  AccountingJournalTypeStatus get journalHistoryStatus => _journalHistoryStatus;
  String? get journalHistoryError => _journalHistoryError;
  AuditHistoryResponse? get journalsModelHistory => _journalsModelHistory;

  AccountingJournalTypeStatus get journalHistoryByIdStatus => _journalHistoryByIdStatus;
  String? get journalHistoryByIdError => _journalHistoryByIdError;

  AuditHistoryByIdResponse<JournalHistoryByIdResponse>? get journalHistoryById => _journalHistoryById;

  List<CurrencyModel> get companyCurrenciesFromUtils => _companyCurrenciesFromUtils;

  Future<AccountingJournalUtilsModel?> fetchUtilsForCompany({required String companyUuid}) async {
    try {
      final utils = await _repository.fetchUtils(companyUuid: companyUuid);
      _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];
      notifyListeners();
      return utils;
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: "AccountingJournalTypeProvider.fetchUtilsForCompany.ApiException");
      rethrow;
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.fetchUtilsForCompany.Exception");
      rethrow;
    }
  }

  void setHasViewPermission(bool value) {
    _hasViewPermission = value;
    notifyListeners();
  }

  void setHasCreatePermission(bool value) {
    _hasCreatePermission = value;
    notifyListeners();
  }

  void setHasEditPermission(bool value) {
    _hasEditPermission = value;
    notifyListeners();
  }

  void setHasDeletePermission(bool value) {
    _hasDeletePermission = value;
    notifyListeners();
  }

  void setHasAuditViewPermission(bool value) {
    _hasAuditViewPermission = value;
    notifyListeners();
  }

  void setPermissions({
    bool? viewPermission,
    bool? createPermission,
    bool? editPermission,
    bool? deletePermission,
    bool? auditViewPermission,
  }) {
    _hasViewPermission = viewPermission ?? _hasViewPermission;
    _hasCreatePermission = createPermission ?? _hasCreatePermission;
    _hasEditPermission = editPermission ?? _hasEditPermission;
    _hasDeletePermission = deletePermission ?? _hasDeletePermission;
    _hasAuditViewPermission = auditViewPermission ?? _hasAuditViewPermission;
    notifyListeners();
  }

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == AccountingJournalTypeStatus.loading || _utilsStatus == AccountingJournalTypeStatus.loaded)) {
      return;
    }

    _utilsStatus = AccountingJournalTypeStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companiesFromUtils = utils?.companies ?? const [];
      _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];

      if (_selectedCompanyUuid == null && _companiesFromUtils.isNotEmpty) {
        _selectedCompanyUuid = _companiesFromUtils.first.id;
      }

      _utilsStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load companies', name: "AccountingJournalTypeProvider.fetchUtils.ApiException");
      _utilsStatus = AccountingJournalTypeStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.fetchUtils.Exception");
      _utilsStatus = AccountingJournalTypeStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(String? uuid) async {
    _selectedCompanyUuid = uuid;
    notifyListeners();

    if (uuid == null) {
      _journals = const [];
      _journalsModelHistory = null;
      _journalHistoryStatus = AccountingJournalTypeStatus.empty;
      notifyListeners();
      return;
    }

    await fetchJournals(companyUuid: uuid);
  }

  Future<void> fetchJournals({required String companyUuid}) async {
    if (_journalListStatus == AccountingJournalTypeStatus.loading) {
      return;
    }

    _journalListStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {
      final journals = await _repository.fetchJournals(companyUuid: companyUuid);
      _journals = journals;
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load journals',
          name: "AccountingJournalTypeProvider.fetchJournals.ApiException");
      _journalListStatus = AccountingJournalTypeStatus.error;
      _journalsError = e.message ?? 'Failed to load journals';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.fetchJournals.Exception");
      _journalListStatus = AccountingJournalTypeStatus.error;
      _journalsError = 'Network error. Please check your connection and try again.';
    }
  }

  Future<void> createJournal({
    required JournalModel journal
  }) async {
    _journalListStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {

      await _repository.createJournal(data: journal.toJson());
      CustomToast.showToast('Journal created successfully', type: ToastType.success);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      await fetchJournals(companyUuid: selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create journal',
          name: "AccountingJournalTypeProvider.createJournal.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to create journal', type: ToastType.error);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.createJournal.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    }
  }

  Map<String, dynamic> _diffJournal(JournalModel originalJournal, JournalModel updatedJournal) {
    final diff = <String, dynamic>{};
    if (originalJournal.name != updatedJournal.name) {
      diff['name'] = updatedJournal.name;
    }
    if (originalJournal.category != updatedJournal.category) {
      diff['category'] = updatedJournal.category;
    }
    if (originalJournal.defaultCurrencyId != updatedJournal.defaultCurrencyId) {
      diff['default_currency_id'] = updatedJournal.defaultCurrencyId;
    }
    if (originalJournal.requiredFields != updatedJournal.requiredFields) {
      diff['required_fields'] = updatedJournal.requiredFields;
    }
    if (originalJournal.requiredFieldsValues != updatedJournal.requiredFieldsValues) {
      diff['required_fields_values'] = updatedJournal.requiredFieldsValues;
    }
    return diff;
  }

  Future<void> updateJournal({
    required JournalModel originalJournal,
    required JournalModel updatedJournal
  }) async {
    _journalListStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {
      final diff = _diffJournal(originalJournal, updatedJournal);
      if (diff.isEmpty) {
        CustomToast.showToast('No changes to update', type: ToastType.warning);
        _journalListStatus = AccountingJournalTypeStatus.loaded;
        notifyListeners();
        return;
      }
      await _repository.updateJournal(journalUuid: originalJournal.id!, data: diff);
      CustomToast.showToast('Journal updated successfully', type: ToastType.success);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      await fetchJournals(companyUuid: _selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update journal',
          name: "AccountingJournalTypeProvider.updateJournal.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to update journal', type: ToastType.error);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.updateJournal.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> deleteJournal({required String journalUuid}) async {
    _journalListStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {
      final message = await _repository.deleteJournal(journalUuid: journalUuid);
      CustomToast.showToast(message ?? 'Journal deleted successfully', type: ToastType.success);
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      await fetchJournals(companyUuid: _selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete journal',
          name: "AccountingJournalTypeProvider.deleteJournal.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to delete journal', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.deleteJournal.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
    finally {
      _journalListStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> fetchJournalsModelHistory({bool force = false}) async {
    if (!force && (_journalHistoryStatus == AccountingJournalTypeStatus.loading || _journalHistoryStatus == AccountingJournalTypeStatus.loaded)) {
      return;
    }

    _journalHistoryStatus = AccountingJournalTypeStatus.loading;
    _journalHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _journalsModelHistory = null;
        _journalHistoryStatus = AccountingJournalTypeStatus.error;
        _journalHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchJournalsModelHistory(companyUuid: companyUuid);
      _journalsModelHistory = history;
      final hasAny = history.history.isNotEmpty;
      _journalHistoryStatus = hasAny ? AccountingJournalTypeStatus.loaded : AccountingJournalTypeStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _journalsModelHistory = null;
      _journalHistoryStatus = AccountingJournalTypeStatus.error;
      _journalHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _journalsModelHistory = null;
      _journalHistoryStatus = AccountingJournalTypeStatus.error;
      _journalHistoryError = 'Network error. Please check your connection and try again.';
    }
  }

  List<String> historyYears() {
    final h = _journalsModelHistory;
    if (h == null) return const [];
    return h.history.map((y) => y.year).toList(growable: false);
  }

  int historyCountForYear(String year) {
    final h = _journalsModelHistory;
    if (h == null) return 0;
    try {
      return h.history.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyMonths(String year) {
    final h = _journalsModelHistory;
    if (h == null) return const [];
    try {
      return h.history.firstWhere((y) => y.year == year).months.map((m) => m.month).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForMonth({required String year, required String month}) {
    final h = _journalsModelHistory;
    if (h == null) return 0;
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyDates({required String year, required String month}) {
    final h = _journalsModelHistory;
    if (h == null) return const [];
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.map((d) => d.date).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForDate({required String year, required String month, required String date}) {
    final h = _journalsModelHistory;
    if (h == null) return 0;
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries.length;
    } catch (_) {
      return 0;
    }
  }

  List<AuditHistoryEntry> historyEntries({required String year, required String month, required String date}) {
    final h = _journalsModelHistory;
    if (h == null) return const [];
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) {
      return const [];
    }
  }

  Future<void> fetchJournalHistoryById({required String journalUuid, bool force = false}) async {
    if (!force && (_journalHistoryByIdStatus == AccountingJournalTypeStatus.loading ||
        (_journalHistoryByIdStatus == AccountingJournalTypeStatus.loaded && _lastJournalHistoryById == journalUuid))) {
      return;
    }

    _lastJournalHistoryById = journalUuid;
    _journalHistoryByIdStatus = AccountingJournalTypeStatus.loading;
    _journalHistoryByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchJournalHistoryById(journalUuid: journalUuid);
      _journalHistoryById = result;
      _journalHistoryByIdStatus = result.history.isEmpty ? AccountingJournalTypeStatus.empty : AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _journalHistoryById = null;
      _journalHistoryByIdStatus = AccountingJournalTypeStatus.error;
      _journalHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _journalHistoryById = null;
      _journalHistoryByIdStatus = AccountingJournalTypeStatus.error;
      _journalHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}