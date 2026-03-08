import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/accounting_journal_type_models.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_journal_repository.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/audit_history_models.dart';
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
  AccountingJournalTypeStatus _journalsStatus = AccountingJournalTypeStatus.initial;
  AccountingJournalTypeStatus _journalHistoryStatus = AccountingJournalTypeStatus.initial;

  AccountingJournalTypeStatus _journalHistoryByIdStatus = AccountingJournalTypeStatus.initial;

  String? _utilsError;
  String? _journalsError;

  List<JournalModel> _journals = const [];

  String? _journalHistoryError;

  String? _journalHistoryByIdError;

  AuditHistoryResponse? _journalsModelHistory;

  String? _lastJournalHistoryById;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  String? _selectedCompanyUuid;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  AccountingJournalTypeStatus get utilsStatus => _utilsStatus;
  AccountingJournalTypeStatus get journalsStatus => _journalsStatus;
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
    if (_journalsStatus == AccountingJournalTypeStatus.loading) {
      return;
    }

    _journalsStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {
      final journals = await _repository.fetchJournals(companyUuid: companyUuid);
      _journals = journals;
      _journalsStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load journals',
          name: "AccountingJournalTypeProvider.fetchJournals.ApiException");
      _journalsStatus = AccountingJournalTypeStatus.error;
      _journalsError = e.message ?? 'Failed to load journals';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingJournalTypeProvider.fetchJournals.Exception");
      _journalsStatus = AccountingJournalTypeStatus.error;
      _journalsError = 'Network error. Please check your connection and try again.';
    }
  }

  Future<void> deleteJournal({required String journalUuid}) async {
    _journalsStatus = AccountingJournalTypeStatus.loading;
    _journalsError = null;
    notifyListeners();

    try {
      final message = await _repository.deleteJournal(journalUuid: journalUuid);
      CustomToast.showToast(message ?? 'Journal deleted successfully', type: ToastType.success);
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
      _journalsStatus = AccountingJournalTypeStatus.loaded;
      notifyListeners();
    }
  }
}