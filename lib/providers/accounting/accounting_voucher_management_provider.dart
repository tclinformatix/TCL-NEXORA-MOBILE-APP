import 'dart:developer';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:nexora/models/accounting_voucher_management_models.dart';
import 'package:nexora/models/accounting_voucher_type_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/currency_model.dart';
import 'package:nexora/models/voucher_history_by_id_response.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/permission_models.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AccountingVoucherManagementProvider extends ChangeNotifier {
  final AccountingVoucherRepository _repository;
  final DownloadManager _downloadManager;

  AccountingVoucherManagementProvider({
    required AccountingVoucherRepository repository,
    required DownloadManager downloadManager,
  })  : _repository = repository,
        _downloadManager = downloadManager;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasOverridePermission = false;
  bool _hasExportPermission = false;
  bool _hasSubmitPermission = false;
  bool _hasResubmitPermission = false;

  AccountingVoucherTypeStatus _utilsStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _vouchersStatus = AccountingVoucherTypeStatus.initial;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  List<VoucherTypeModel> _companyVouchersFromUtils = const [];
  List<UtilsCompanyFiscalPeriodModel> _companyFiscalPeriodsFromUtils = const [];
  List<CurrencyModel> _companyCurrenciesFromUtils = const [];
  List<String> _companyVoucherStatuses = const [];

  AccountingVoucherTypeStatus _vouchersHistoryStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.initial;

  String? _selectedCompanyUuid;
  String? _selectedVoucherTypeUuid;
  DateTime? _selectedDateFrom;
  DateTime? _selectedDateTo;
  String? _selectedVoucherEntryStatus;

  String? _utilsError;

  int? _currentPage;
  int? _totalPages;

  List<VoucherModelBasic> _vouchers = const [];

  AuditHistoryResponse? _vouchersModelHistory;
  AuditHistoryByIdResponse<VoucherHistoryByIdResponse>? _voucherHistoryById;
  String? _lastVoucherHistoryById;

  String? _vouchersError;
  String? _vouchersHistoryError;
  String? _voucherTypeHistoryByIdError;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasOverridePermission => _hasOverridePermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasSubmitPermission => _hasSubmitPermission;
  bool get hasResubmitPermission => _hasResubmitPermission;

  AccountingVoucherTypeStatus get utilsStatus => _utilsStatus;
  AccountingVoucherTypeStatus get vouchersStatus => _vouchersStatus;
  AccountingVoucherTypeStatus get vouchersHistoryStatus => _vouchersHistoryStatus;
  AccountingVoucherTypeStatus get voucherHistoryByIdStatus => _voucherTypeHistoryByIdStatus;
  String? get voucherHistoryByIdError => _voucherTypeHistoryByIdError;
  String? get vouchersError => _vouchersError;
  String? get vouchersHistoryError => _vouchersHistoryError;

  List<AccountingConfigCompanyModel> get companies => _companiesFromUtils;
  List<VoucherTypeModel> get companyVoucherTypes => _companyVouchersFromUtils;
  List<UtilsCompanyFiscalPeriodModel> get companyFiscalPeriods => _companyFiscalPeriodsFromUtils;
  List<CurrencyModel> get companyCurrencies => _companyCurrenciesFromUtils;
  List<String> get companyVoucherStatuses => _companyVoucherStatuses;

  String? get selectedCompanyUuid => _selectedCompanyUuid;
  String? get selectedVoucherUuid => _selectedVoucherTypeUuid;
  DateTime? get selectedDateFrom => _selectedDateFrom;
  DateTime? get selectedDateTo => _selectedDateTo;
  String? get selectedVoucherStatus => _selectedVoucherEntryStatus;

  AccountingConfigCompanyModel? get selectedCompany {
    final uuid = _selectedCompanyUuid;
    if (uuid == null) return null;
    try {
      return _companiesFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  Future<AccountingVoucherUtilsModel?> fetchUtilsForActionModal({required String companyUuid}) async {
    final utils = await _repository.fetchUtils(companyUuid: companyUuid);
    return utils;
  }

  VoucherTypeModel? get selectedVoucherType {
    final uuid = _selectedVoucherTypeUuid;
    if (uuid == null) return null;
    try {
      return _companyVouchersFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  String? get utilsError => _utilsError;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _currentPage! < _totalPages!;

  List<VoucherModelBasic> get vouchers => _vouchers;

  AuditHistoryResponse? get vouchersModelHistory => _vouchersModelHistory;
  AuditHistoryByIdResponse<VoucherHistoryByIdResponse>? get voucherHistoryById => _voucherHistoryById;

  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.approve,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.reject,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.override,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.export,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.submit,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherManagement,
          PermissionAction.resubmit,
        ),
      ],
      userId:
      permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    bool viewPermission = false;
    bool editPermission = false;
    bool deletePermission = false;
    bool createPermission = false;
    bool auditViewPermission = false;
    bool auditViewModelPermission = false;
    bool approvePermission = false;
    bool rejectPermission = false;
    bool overridePermission = false;
    bool exportPermission = false;
    bool submitPermission = false;
    bool resubmitPermission = false;

    for (var result in permissionResult) {
      switch (result.action) {
        case PermissionAction.view:
          viewPermission = result.allowed;
          break;
        case PermissionAction.create:
          createPermission = result.allowed;
          break;
        case PermissionAction.update:
          editPermission = result.allowed;
          break;
        case PermissionAction.delete:
          deletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          auditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          auditViewModelPermission = result.allowed;
          break;
        case PermissionAction.approve:
          approvePermission = result.allowed;
          break;
        case PermissionAction.reject:
          rejectPermission = result.allowed;
          break;
        case PermissionAction.override:
          overridePermission = result.allowed;
          break;
        case PermissionAction.export:
          exportPermission = result.allowed;
          break;
        case PermissionAction.submit:
          submitPermission = result.allowed;
          break;
        case PermissionAction.resubmit:
          resubmitPermission = result.allowed;
          break;
      }
    }

    setPermissions(
      viewPermission: viewPermission,
      editPermission: editPermission,
      deletePermission: deletePermission,
      createPermission: createPermission,
      auditViewPermission: auditViewPermission,
      auditViewModelPermission: auditViewModelPermission,
      approvePermission: approvePermission,
      rejectPermission: rejectPermission,
      overridePermission: overridePermission,
      exportPermission: exportPermission,
      submitPermission: submitPermission,
      resubmitPermission: resubmitPermission,
    );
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

  void setHasAuditViewModelPermission(bool value) {
    _hasAuditViewModelPermission = value;
    notifyListeners();
  }

  void setHasApprovePermission(bool value) {
    _hasApprovePermission = value;
    notifyListeners();
  }

  void setHasRejectPermission(bool value) {
    _hasRejectPermission = value;
    notifyListeners();
  }

  void setHasOverridePermission(bool value) {
    _hasOverridePermission = value;
    notifyListeners();
  }

  void setHasExportPermission(bool value) {
    _hasExportPermission = value;
    notifyListeners();
  }

  void setSubmitPermission(bool value) {
    _hasSubmitPermission = value;
    notifyListeners();
  }

  void setResubmitPermission(bool value) {
    _hasResubmitPermission = value;
    notifyListeners();
  }

  void setPermissions({
    bool? viewPermission,
    bool? createPermission,
    bool? editPermission,
    bool? deletePermission,
    bool? auditViewPermission,
    bool? auditViewModelPermission,
    bool? approvePermission,
    bool? rejectPermission,
    bool? overridePermission,
    bool? exportPermission,
    bool? submitPermission,
    bool? resubmitPermission,
  }) {
    _hasViewPermission = viewPermission ?? _hasViewPermission;
    _hasCreatePermission = createPermission ?? _hasCreatePermission;
    _hasEditPermission = editPermission ?? _hasEditPermission;
    _hasDeletePermission = deletePermission ?? _hasDeletePermission;
    _hasAuditViewPermission = auditViewPermission ?? _hasAuditViewPermission;
    _hasAuditViewModelPermission = auditViewModelPermission ?? _hasAuditViewModelPermission;
    _hasApprovePermission = approvePermission ?? _hasApprovePermission;
    _hasRejectPermission = rejectPermission ?? _hasRejectPermission;
    _hasOverridePermission = overridePermission ?? _hasOverridePermission;
    _hasExportPermission = exportPermission ?? _hasExportPermission;
    _hasSubmitPermission = submitPermission ?? _hasSubmitPermission;
    _hasResubmitPermission = resubmitPermission ?? _hasResubmitPermission;
    notifyListeners();
  }

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == AccountingVoucherTypeStatus.loading || _utilsStatus == AccountingVoucherTypeStatus.loaded)) {
      return;
    }

    _utilsStatus = AccountingVoucherTypeStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      AccountingVoucherUtilsModel? utils = await _repository.fetchUtils(companyUuid: _selectedCompanyUuid);
      _companiesFromUtils = utils?.companies ?? const [];
      if (_selectedCompanyUuid == null && _companiesFromUtils.isNotEmpty) {
        _selectedCompanyUuid = _companiesFromUtils.first.id;
        utils = await _repository.fetchUtils(companyUuid: _selectedCompanyUuid);
      }
      _companyVouchersFromUtils = utils?.companyVoucherTypes ?? const [];
      _companyFiscalPeriodsFromUtils = utils?.companyFiscalPeriods ?? const [];
      _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];
      _companyVoucherStatuses = utils?.voucherStatuses ?? const [];

      _utilsStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load companies', name: "AccountingVoucherTypeProvider.fetchUtils.ApiException");
      _utilsStatus = AccountingVoucherTypeStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.fetchUtils.Exception");
      _utilsStatus = AccountingVoucherTypeStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(String? uuid) async {
    _selectedCompanyUuid = uuid;
    notifyListeners();

    if (uuid == null) {
      _vouchers = const [];
      // _vouchersModelHistory = null;
      _vouchersStatus = AccountingVoucherTypeStatus.empty;

      // _journals = const [];
      // _journalsModelHistory = null;
      _vouchersHistoryStatus = AccountingVoucherTypeStatus.empty;
      notifyListeners();
      return;
    }

    await fetchUtils(force: true);
    await fetchVouchers();
    // await fetchJournals(companyUuid: uuid);
  }

  Future<void> selectVoucherType(String? uuid) async {
    _selectedVoucherTypeUuid = uuid;
    notifyListeners();
    await fetchVouchers();
  }

  Future<void> selectFilterDateFrom(DateTime? date) async {
    _selectedDateFrom = date;
    notifyListeners();
    await fetchVouchers();
  }

  Future<void> selectFilterDateTo(DateTime? date) async {
    _selectedDateTo = date;
    notifyListeners();
    await fetchVouchers();
  }

  Future<void> selectVoucherStatus(String? voucherEntryStatus) async {
    _selectedVoucherEntryStatus = voucherEntryStatus;
    notifyListeners();
    await fetchVouchers();
  }

  Future<void> clearFilters() async {
    _selectedCompanyUuid = null;
    _selectedVoucherTypeUuid = null;
    _selectedDateFrom = null;
    _selectedDateTo = null;
    _selectedVoucherEntryStatus = null;
    await fetchVouchers();
  }

  Future<void> fetchVouchers({String? searchText, int? page}) async {
    if (_vouchersStatus == AccountingVoucherTypeStatus.loading) {
      return;
    }

    _vouchersStatus = AccountingVoucherTypeStatus.loading;
    _vouchersError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchVoucherEntries(
        companyUuid: _selectedCompanyUuid!,
        voucherTypeUuid: _selectedVoucherTypeUuid,
        dateFrom: _selectedDateFrom,
        dateTo: _selectedDateTo,
        voucherEntryStatus: _selectedVoucherEntryStatus,
        search: searchText,
        page: page,
      );

      _vouchers = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;

      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load vouchers', name: "AccountingVoucherTypeProvider.fetchVouchers.ApiException");
      _vouchersStatus = AccountingVoucherTypeStatus.error;
      _vouchersError = e.message ?? 'Failed to load vouchers';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.fetchVouchers.Exception");
      _vouchersStatus = AccountingVoucherTypeStatus.error;
      _vouchersError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchVouchers(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchVouchers(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchVouchers(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchVouchers(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > _totalPages!) return;
    await fetchVouchers(page: page);
  }

  Future<void> archiveVoucherEntry(String voucherUuid) async {
    _vouchersStatus = AccountingVoucherTypeStatus.loading;
    _vouchersError = null;
    notifyListeners();

    try {
      final message = await _repository.archiveVoucherEntry(voucherUuid: voucherUuid);
      CustomToast.showToast(message ?? 'Voucher archived successfully');
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVouchers();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to archive voucher');
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.');
    }
    finally {
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> createVoucherEntry({required Map<String, dynamic> data}) async {
    _vouchersStatus = AccountingVoucherTypeStatus.loading;
    _vouchersError = null;
    notifyListeners();

    try {
      await _repository.createVoucherEntry(data: data);
      CustomToast.showToast('Voucher created successfully', type: ToastType.success);
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVouchers();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create voucher entry',
        name: 'AccountingVoucherManagementProvider.createVoucherEntry.ApiException',
      );
      CustomToast.showToast(e.message ?? 'Failed to create voucher', type: ToastType.error);
    } catch (e) {
      log(
        e.toString(),
        name: 'AccountingVoucherManagementProvider.createVoucherEntry.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> updateVoucherEntry({required String voucherUuid, required Map<String, dynamic> data}) async {
    _vouchersStatus = AccountingVoucherTypeStatus.loading;
    notifyListeners();

    try {
      if (data.isEmpty) {
        CustomToast.showToast('No changes to update', type: ToastType.warning);
        _vouchersStatus = AccountingVoucherTypeStatus.loaded;
        notifyListeners();
        return;
      }

      await _repository.updateVoucherEntry(voucherUuid: voucherUuid, data: data);
      CustomToast.showToast('Voucher updated successfully', type: ToastType.success);
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVouchers();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update voucher entry',
        name: 'AccountingVoucherManagementProvider.updateVoucherEntry.ApiException',
      );
      CustomToast.showToast(e.message ?? 'Failed to update voucher', type: ToastType.error);
    } catch (e) {
      log(
        e.toString(),
        name: 'AccountingVoucherManagementProvider.updateVoucherEntry.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _vouchersStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<DownloadResult?> exportVoucherPdf({
    required String voucherUuid,
    required String voucherNumber,
  }) async {
    try {
      final url = _repository.buildVoucherExportPdfUrl(voucherUuid: voucherUuid);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final filename = 'Voucher_${voucherNumber}_$ts.pdf';

      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: MimeType.pdf,
      );
      return result;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Export failed', type: ToastType.error);
      return null;
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<void> submitVoucher({required String voucherUuid}) async {
    try {
      final message = await _repository.submitVoucherEntry(voucherUuid: voucherUuid);
      CustomToast.showToast(message ?? 'Voucher submitted', type: ToastType.success);
      await fetchVouchers();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to submit voucher', type: ToastType.error);
    } catch (_) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchVouchersModelHistory({bool force = false}) async {
    if (!force && (_vouchersHistoryStatus == AccountingVoucherTypeStatus.loading || _vouchersHistoryStatus == AccountingVoucherTypeStatus.loaded)) {
      return;
    }

    _vouchersHistoryStatus = AccountingVoucherTypeStatus.loading;
    _vouchersHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _vouchersModelHistory = null;
        _vouchersHistoryStatus = AccountingVoucherTypeStatus.error;
        _vouchersHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchVouchersModelHistory();
      _vouchersModelHistory = history;
      final hasAny = history.history.isNotEmpty;
      _vouchersHistoryStatus = hasAny ? AccountingVoucherTypeStatus.loaded : AccountingVoucherTypeStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _vouchersModelHistory = null;
      _vouchersHistoryStatus = AccountingVoucherTypeStatus.error;
      _vouchersHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _vouchersModelHistory = null;
      _vouchersHistoryStatus = AccountingVoucherTypeStatus.error;
      _vouchersHistoryError = 'Network error. Please check your connection and try again.';
    }
  }

  List<String> historyYears() {
    final h = _vouchersModelHistory;
    if (h == null) return const [];
    return h.history.map((y) => y.year).toList(growable: false);
  }

  int historyCountForYear(String year) {
    final h = _vouchersModelHistory;
    if (h == null) return 0;
    try {
      return h.history.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyMonths(String year) {
    final h = _vouchersModelHistory;
    if (h == null) return const [];
    try {
      return h.history.firstWhere((y) => y.year == year).months.map((m) => m.month).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForMonth({required String year, required String month}) {
    final h = _vouchersModelHistory;
    if (h == null) return 0;
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyDates({required String year, required String month}) {
    final h = _vouchersModelHistory;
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
    final h = _vouchersModelHistory;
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
    final h = _vouchersModelHistory;
    if (h == null) return const [];
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) {
      return const [];
    }
  }

  Future<void> fetchVoucherHistoryById({required String voucherUuid, bool force = false}) async {
    if (!force && (_voucherTypeHistoryByIdStatus == AccountingVoucherTypeStatus.loading ||
        (_voucherTypeHistoryByIdStatus == AccountingVoucherTypeStatus.loaded && _lastVoucherHistoryById == voucherUuid))) {
      return;
    }

    _lastVoucherHistoryById = voucherUuid;
    _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypeHistoryByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchVoucherHistoryById(voucherUuid: voucherUuid);
      _voucherHistoryById = result;
      _voucherTypeHistoryByIdStatus = result.history.isEmpty ? AccountingVoucherTypeStatus.empty : AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _voucherHistoryById = null;
      _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _voucherHistoryById = null;
      _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}