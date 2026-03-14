import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/accounting_voucher_type_models.dart';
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

  AccountingVoucherManagementProvider({
    required AccountingVoucherRepository repository
  }) : _repository = repository;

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

  AccountingVoucherTypeStatus _utilsStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _vouchersStatus = AccountingVoucherTypeStatus.initial;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  List<VoucherTypeModel> _companyVouchersFromUtils = const [];
  List<String> _companyVoucherStatuses = const [];

  String? _selectedCompanyUuid;
  String? _selectedVoucherUuid;
  DateTime? _selectedDateFrom;
  DateTime? _selectedDateTo;
  String? _selectedVoucherEntryStatus;

  String? _utilsError;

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

  AccountingVoucherTypeStatus get utilsStatus => _utilsStatus;
  AccountingVoucherTypeStatus get vouchersStatus => _vouchersStatus;

  List<AccountingConfigCompanyModel> get companies => _companiesFromUtils;
  List<VoucherTypeModel> get companyVoucherTypes => _companyVouchersFromUtils;
  List<String> get companyVoucherStatuses => _companyVoucherStatuses;

  String? get selectedCompanyUuid => _selectedCompanyUuid;
  String? get selectedVoucherUuid => _selectedVoucherUuid;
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

  VoucherTypeModel? get selectedVoucher {
    final uuid = _selectedVoucherUuid;
    if (uuid == null) return null;
    try {
      return _companyVouchersFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  String? get utilsError => _utilsError;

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
      exportPermission: exportPermission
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
      // _vouchers = const [];
      // _vouchersModelHistory = null;
      _vouchersStatus = AccountingVoucherTypeStatus.empty;
      await fetchUtils(force: true);
      // _journals = const [];
      // _journalsModelHistory = null;
      // _journalHistoryStatus = AccountingJournalTypeStatus.empty;
      notifyListeners();
      return;
    }

    // await fetchJournals(companyUuid: uuid);
  }

  Future<void> selectVoucher(String? uuid) async {
    _selectedVoucherUuid = uuid;
    notifyListeners();
  }

  Future<void> selectFilterDateFrom(DateTime? date) async {
    _selectedDateFrom = date;
    notifyListeners();
  }

  Future<void> selectFilterDateTo(DateTime? date) async {
    _selectedDateTo = date;
    notifyListeners();
  }

  Future<void> selectVoucherStatus(String? voucherEntryStatus) async {
    _selectedVoucherEntryStatus = voucherEntryStatus;
    notifyListeners();
  }

  Future<void> clearFilters() async {
    _selectedCompanyUuid = null;
    _selectedVoucherUuid = null;
    _selectedDateFrom = null;
    _selectedDateTo = null;
    _selectedVoucherEntryStatus = null;
    notifyListeners();
  }

}