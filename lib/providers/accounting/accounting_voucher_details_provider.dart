import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import 'package:nexora/models/accounting_voucher_management_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/accounting_voucher_type_models.dart';
import '../../models/currency_model.dart';
import '../../models/permission_models.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AccountingVoucherDetailsProvider extends ChangeNotifier {
  final AccountingVoucherRepository _repository;
  final ErpSignatoryApprovalsRepository _signatoryRepository;
  final DownloadManager _downloadManager;

  AccountingVoucherDetailsProvider({
    required AccountingVoucherRepository repository,
    required ErpSignatoryApprovalsRepository signatoryRepository,
    required DownloadManager downloadManager,
  }) : _repository = repository,
      _signatoryRepository = signatoryRepository,
      _downloadManager = downloadManager;

  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasExportPermission = false;
  bool _hasSubmitPermission = false;
  bool _hasResubmitPermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasOverridePermission = false;
  bool _hasAuditViewPermission = false;

  bool _canResubmit = false;

  VoucherDetailModel? _voucherDetails;

  AccountingVoucherTypeStatus _actionStatus = AccountingVoucherTypeStatus.initial;
  String? _actionError;

  AccountingVoucherTypeStatus _utilsStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _voucherStatus = AccountingVoucherTypeStatus.initial;

  AccountingVoucherTypeStatus _signatoryEntryAuditHistoryStatus = AccountingVoucherTypeStatus.initial;
  String? _signatoryEntryAuditHistoryError;

  AuditHistoryByIdResponse? _signatoryEntryAuditHistoryById;
  AuditHistoryByIdResponse? get signatoryEntryAuditHistoryById => _signatoryEntryAuditHistoryById;

  AccountingVoucherTypeStatus get signatoryEntryAuditHistoryStatus => _signatoryEntryAuditHistoryStatus;
  String? get signatoryEntryAuditHistoryError => _signatoryEntryAuditHistoryError;

  String? _utilsError;
  String? _voucherError;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  String? _selectedCompanyUuid;
  List<VoucherTypeModel> _companyVouchersFromUtils = const [];
  List<UtilsCompanyFiscalPeriodModel> _companyFiscalPeriodsFromUtils = const [];
  List<CurrencyModel> _companyCurrenciesFromUtils = const [];
  List<String> _companyVoucherStatuses = const [];

  List<VoucherLinesUtilsAccountModel> _companyVoucherAccountsFromUtils = const [];
  List<VoucherLinesUtilsCostCenterModel> _companyVoucherCostCentersFromUtils = const [];

  String _voucherLinesSearchText = '';

  bool get canResubmit => _canResubmit;

  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasSubmitPermission => _hasSubmitPermission;
  bool get hasResubmitPermission => _hasResubmitPermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasOverridePermission => _hasOverridePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  VoucherDetailModel? get voucherDetails => _voucherDetails;

  AccountingVoucherTypeStatus get actionStatus => _actionStatus;
  String? get actionError => _actionError;

  AccountingVoucherTypeStatus get voucherStatus => _voucherStatus;
  String? get voucherError => _voucherError;

  AccountingVoucherTypeStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;

  String? get selectedCompanyUuid => _selectedCompanyUuid;
  List<AccountingConfigCompanyModel> get companiesFromUtils => _companiesFromUtils;
  List<VoucherTypeModel> get companyVoucherTypes => _companyVouchersFromUtils;
  List<UtilsCompanyFiscalPeriodModel> get companyFiscalPeriods => _companyFiscalPeriodsFromUtils;
  List<CurrencyModel> get companyCurrencies => _companyCurrenciesFromUtils;
  List<String> get companyVoucherStatuses => _companyVoucherStatuses;

  List<VoucherLinesUtilsAccountModel> get companyVoucherAccountsFromUtils => _companyVoucherAccountsFromUtils;
  List<VoucherLinesUtilsCostCenterModel> get companyVoucherCostCentersFromUtils => _companyVoucherCostCentersFromUtils;

  String get voucherLinesSearchText => _voucherLinesSearchText;

  List<VoucherLineModel> get filteredVoucherLines {
    final details = _voucherDetails;
    if (details == null) return const [];
    final q = _voucherLinesSearchText.trim().toLowerCase();
    if (q.isEmpty) return details.lines;
    return details.lines.where((l) {
      final a = l.accountName.toLowerCase();
      final cc = l.costCenterName.toLowerCase();
      final d = l.description?.toLowerCase();
      return a.contains(q) || cc.contains(q) || (d != null && d.contains(q));
    }).toList(growable: false);
  }

  Future<void> reverseVoucher({required String voucherUuid, required String reason}) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      final message = await _repository.reverseVoucherEntry(voucherUuid: voucherUuid, reason: reason);
      CustomToast.showToast(message ?? 'Voucher reversed', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      await fetchCanResubmit(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to reverse voucher';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  AccountingConfigCompanyModel? get selectedCompany {
    final uuid = _selectedCompanyUuid;
    if (uuid == null) return null;
    try {
      return _companiesFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  void setCanResubmit(bool value) {
    _canResubmit = value;
    notifyListeners();
  }

  void setPermissions({
    required bool createPermission,
    required bool editPermission,
    required bool exportPermission,
    required bool submitPermission,
    required bool resubmitPermission,
    required bool approvePermission,
    required bool rejectPermission,
    required bool overridePermission,
    required bool auditViewPermission,
  }) {
    _hasCreatePermission = createPermission;
    _hasEditPermission = editPermission;
    _hasExportPermission = exportPermission;
    _hasSubmitPermission = submitPermission;
    _hasResubmitPermission = resubmitPermission;
    _hasApprovePermission = approvePermission;
    _hasRejectPermission = rejectPermission;
    _hasOverridePermission = overridePermission;
    _hasAuditViewPermission = auditViewPermission;

    notifyListeners();
  }

  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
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
          PermissionAction.auditView,
        ),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    bool createPermission = false;
    bool editPermission = false;
    bool exportPermission = false;
    bool submitPermission = false;
    bool resubmitPermission = false;
    bool approvePermission = false;
    bool rejectPermission = false;
    bool overridePermission = false;
    bool auditViewPermission = false;

    for (final result in permissionResult) {
      switch (result.action) {
        case PermissionAction.create:
          createPermission = result.allowed;
          break;
        case PermissionAction.update:
          editPermission = result.allowed;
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
        case PermissionAction.approve:
          approvePermission = result.allowed;
          break;
        case PermissionAction.reject:
          rejectPermission = result.allowed;
          break;
        case PermissionAction.override:
          overridePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          auditViewPermission = result.allowed;
          break;
      }
    }

    setPermissions(
      createPermission: createPermission,
      editPermission: editPermission,
      exportPermission: exportPermission,
      submitPermission: submitPermission,
      resubmitPermission: resubmitPermission,
      approvePermission: approvePermission,
      rejectPermission: rejectPermission,
      overridePermission: overridePermission,
      auditViewPermission: auditViewPermission,
    );
  }

  void setVoucherLinesSearchText(String value) {
    _voucherLinesSearchText = value;
    notifyListeners();
  }

  Future<void> fetchVoucherEntryById({required String voucherUuid}) async {
    if (_voucherStatus == AccountingVoucherTypeStatus.loading) {
      return;
    }

    _voucherStatus = AccountingVoucherTypeStatus.loading;
    _voucherError = null;
    notifyListeners();

    try {
      _voucherDetails = await _repository.fetchVoucherEntryById(voucherUuid: voucherUuid);
      _voucherStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      _voucherStatus = AccountingVoucherTypeStatus.error;
      _voucherError = e.message ?? 'Failed to load Voucher details.';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'VoucherDetailsProvider.fetchVoucherEntryById.error');
      _voucherStatus = AccountingVoucherTypeStatus.error;
      _voucherError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchUtils() async {
    if (_utilsStatus == AccountingVoucherTypeStatus.loading) {
      return;
    }

    _utilsStatus = AccountingVoucherTypeStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      List<Future> utilsFutures = [
        _repository.fetchUtils(companyUuid: _selectedCompanyUuid)
      ];
      if (_selectedCompanyUuid != null) {
        utilsFutures.add(_repository.fetchVoucherLinesUtils(companyUuid: _selectedCompanyUuid!));
      }
      final utilsFuturesResult = await Future.wait(utilsFutures);
      AccountingVoucherUtilsModel? utils = utilsFuturesResult[0] as AccountingVoucherUtilsModel?;
      VoucherLinesUtilsModel? voucherLinesUtils;

      if (_selectedCompanyUuid != null) {
        voucherLinesUtils = utilsFuturesResult[1] as VoucherLinesUtilsModel?;
      }

      _companiesFromUtils = utils?.companies ?? const [];
      if (_selectedCompanyUuid == null && _companiesFromUtils.isNotEmpty) {
        _selectedCompanyUuid = _companiesFromUtils.first.id;
        utils = await _repository.fetchUtils(companyUuid: _selectedCompanyUuid);
        voucherLinesUtils = await _repository.fetchVoucherLinesUtils(companyUuid: _selectedCompanyUuid!);
      }
      _companyVouchersFromUtils = utils?.companyVoucherTypes ?? const [];
      _companyFiscalPeriodsFromUtils = utils?.companyFiscalPeriods ?? const [];
      _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];
      _companyVoucherStatuses = utils?.voucherStatuses ?? const [];
      _companyVoucherAccountsFromUtils = voucherLinesUtils?.accounts ?? const [];
      _companyVoucherCostCentersFromUtils = voucherLinesUtils?.costCenters ?? const [];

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

  Future<void> fetchCanResubmit({required String voucherUuid}) async {
    try {
      final can = await _repository.canResubmitVoucherEntry(voucherUuid: voucherUuid);
      _canResubmit = can;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to check can resubmit', name: 'AccountingVoucherDetailsProvider.fetchCanResubmit.ApiException');
      _canResubmit = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AccountingVoucherDetailsProvider.fetchCanResubmit.Exception');
      _canResubmit = false;
      notifyListeners();
    }
  }

  Future<void> submitVoucher({required String voucherUuid}) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      final message = await _repository.submitVoucherEntry(voucherUuid: voucherUuid);
      CustomToast.showToast(message ?? 'Voucher submitted', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      await fetchCanResubmit(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to submit voucher';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> resubmitVoucher({required String voucherUuid}) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      final message = await _repository.resubmitVoucherEntry(voucherUuid: voucherUuid);
      CustomToast.showToast(message ?? 'Voucher resubmitted', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      await fetchCanResubmit(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to resubmit voucher';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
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

  Future<void> updateVoucherInformation({
    required String voucherUuid,
    required Map<String, dynamic> data,
  }) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      if (data.isEmpty) {
        CustomToast.showToast('No changes to update', type: ToastType.warning);
        _actionStatus = AccountingVoucherTypeStatus.loaded;
        notifyListeners();
        return;
      }
      await _repository.updateVoucherEntry(voucherUuid: voucherUuid, data: data);
      CustomToast.showToast('Voucher updated successfully', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }
  
  AccountingVoucherTypeStatus _signatoryActionStatus = AccountingVoucherTypeStatus.initial;
  String? _signatoryActionError;

  AccountingVoucherTypeStatus get signatoryActionStatus => _signatoryActionStatus;
  String? get signatoryActionError => _signatoryActionError;
  
  Future<void> signatoryApprove(String signatoryLayerId, String comments) async {
    _signatoryActionStatus = AccountingVoucherTypeStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.approve(signatoryLayerId, comments);
      CustomToast.showToast('Signatory approved', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryReject(String signatoryLayerId, String comments) async {
    _signatoryActionStatus = AccountingVoucherTypeStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.reject(signatoryLayerId, comments);
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError =
      'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryOverrideApprove(String voucherEntryUuid, String comments) async {
    _signatoryActionStatus = AccountingVoucherTypeStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.overrideApprove("journalentry", voucherEntryUuid, comments);
      CustomToast.showToast('Signatory approved', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryOverrideReject(String voucherEntryUuid, String comments) async {
    _signatoryActionStatus = AccountingVoucherTypeStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.overrideReject("journalentry", voucherEntryUuid, comments);
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = AccountingVoucherTypeStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchSignatoryEntryHistoryById({required String signatoryLayerEntryPk}) async {
    _signatoryEntryAuditHistoryStatus = AccountingVoucherTypeStatus.loading;
    _signatoryEntryAuditHistoryError = null;
    _signatoryEntryAuditHistoryById = null;

    notifyListeners();

    try {
      _signatoryEntryAuditHistoryById = await _signatoryRepository.getApprovalHistoryById(signatoryLayerEntryPk);
      _signatoryEntryAuditHistoryStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _signatoryEntryAuditHistoryStatus = AccountingVoucherTypeStatus.error;
      _signatoryEntryAuditHistoryError = e.message ?? 'Failed to fetch signatory entry history';
      CustomToast.showToast(_signatoryEntryAuditHistoryError!, type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _signatoryEntryAuditHistoryStatus = AccountingVoucherTypeStatus.error;
      _signatoryEntryAuditHistoryError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryEntryAuditHistoryError!, type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> createVoucherLine({
    required String voucherUuid,
    required int accountId,
    required String costCenterId,
    required double debit,
    required double credit,
    String? description,
  }) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      await _repository.createVoucherLine(
        voucherUuid: voucherUuid,
        accountId: accountId,
        costCenterId: costCenterId,
        debit: debit,
        credit: credit,
        description: description,
      );
      CustomToast.showToast('Voucher line added', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to add voucher line';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> updateVoucherLine({
    required String voucherUuid,
    required String voucherLineUuid,
    int? accountId,
    String? costCenterId,
    double? debit,
    double? credit,
    String? description,
  }) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      await _repository.updateVoucherLine(
        voucherLineUuid: voucherLineUuid,
        accountId: accountId,
        costCenterId: costCenterId,
        debit: debit,
        credit: credit,
        description: description,
      );
      CustomToast.showToast('Voucher line updated', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to update voucher line';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> deleteVoucherLine({
    required String voucherUuid,
    required String voucherLineUuid,
  }) async {
    _actionStatus = AccountingVoucherTypeStatus.loading;
    _actionError = null;
    notifyListeners();
    try {
      final message = await _repository.deleteVoucherLine(voucherLineUuid: voucherLineUuid);
      CustomToast.showToast(message ?? 'Voucher line deleted', type: ToastType.success);
      await fetchVoucherEntryById(voucherUuid: voucherUuid);
      _actionStatus = AccountingVoucherTypeStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = e.message ?? 'Failed to delete voucher line';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (_) {
      _actionStatus = AccountingVoucherTypeStatus.error;
      _actionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

}