import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/accounting_voucher_type_models.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/voucher_history_by_id_response.dart';
import '../../models/currency_model.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AccountingVoucherTypeProvider extends ChangeNotifier {
  final AccountingVoucherRepository _repository;

  AccountingVoucherTypeProvider({
    required AccountingVoucherRepository repository
  }) : _repository = repository;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;


  AccountingVoucherTypeStatus _utilsStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _voucherTypesStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.initial;

  AccountingVoucherTypeStatus _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.initial;

  String? _utilsError;
  String? _voucherTypesError;

  List<VoucherTypeModel> _voucherTypes = const [];

  String? _voucherTypeHistoryError;

  String? _voucherTypeHistoryByIdError;

  AuditHistoryResponse? _voucherTypesModelHistory;

  AuditHistoryByIdResponse<VoucherTypeHistoryByIdResponse>? _voucherTypeHistoryById;

  String? _lastVoucherTypeHistoryById;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  String? _selectedCompanyUuid;

  List<CurrencyModel> _companyCurrenciesFromUtils = const [];

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  AccountingVoucherTypeStatus get utilsStatus => _utilsStatus;
  AccountingVoucherTypeStatus get voucherTypesStatus => _voucherTypesStatus;
  String? get utilsError => _utilsError;
  String? get voucherTypesError => _voucherTypesError;

  List<VoucherTypeModel> get voucherTypes => _voucherTypes;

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

  AccountingVoucherTypeStatus get voucherTypeHistoryStatus => _voucherTypeHistoryStatus;
  String? get voucherTypeHistoryError => _voucherTypeHistoryError;
  AuditHistoryResponse? get voucherTypesModelHistory => _voucherTypesModelHistory;

  AccountingVoucherTypeStatus get voucherTypeHistoryByIdStatus => _voucherTypeHistoryByIdStatus;
  String? get voucherTypeHistoryByIdError => _voucherTypeHistoryByIdError;

  AuditHistoryByIdResponse<VoucherTypeHistoryByIdResponse>? get voucherTypeHistoryById => _voucherTypeHistoryById;

  List<CurrencyModel> get companyCurrenciesFromUtils => _companyCurrenciesFromUtils;

  // Future<AccountingVoucherUtilsModel?> fetchUtilsForCompany({required String companyUuid}) async {
  //   try {
  //     final utils = await _repository.fetchUtils(companyUuid: companyUuid);
  //     _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];
  //     notifyListeners();
  //     return utils;
  //   } on ApiException catch (e) {
  //     log(e.message ?? 'Failed to load utils', name: "AccountingVoucherTypeProvider.fetchUtilsForCompany.ApiException");
  //     rethrow;
  //   } catch (e) {
  //     log(e.toString(), name: "AccountingVoucherTypeProvider.fetchUtilsForCompany.Exception");
  //     rethrow;
  //   }
  // }

  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.voucherTypeManagement,
          PermissionAction.auditViewModel,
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
      }
    }

    setPermissions(
        viewPermission: viewPermission,
        editPermission: editPermission,
        deletePermission: deletePermission,
        createPermission: createPermission,
        auditViewPermission: auditViewPermission,
        auditViewModelPermission: auditViewModelPermission,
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

  void setPermissions({
    bool? viewPermission,
    bool? createPermission,
    bool? editPermission,
    bool? deletePermission,
    bool? auditViewPermission,
    bool? auditViewModelPermission,
  }) {
    _hasViewPermission = viewPermission ?? _hasViewPermission;
    _hasCreatePermission = createPermission ?? _hasCreatePermission;
    _hasEditPermission = editPermission ?? _hasEditPermission;
    _hasDeletePermission = deletePermission ?? _hasDeletePermission;
    _hasAuditViewPermission = auditViewPermission ?? _hasAuditViewPermission;
    _hasAuditViewModelPermission = auditViewModelPermission ?? _hasAuditViewModelPermission;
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
      _companyCurrenciesFromUtils = utils?.companyCurrencies ?? const [];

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

  Future<AccountingVoucherUtilsModel?> fetchUtilsForActionModal({required String companyUuid}) async {
    final utils = await _repository.fetchUtils(companyUuid: companyUuid);
    return utils;
  }

  Future<void> selectCompany(String? uuid) async {
    _selectedCompanyUuid = uuid;
    notifyListeners();

    if (uuid == null) {
      _voucherTypes = const [];
      _voucherTypesModelHistory = null;
      _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.empty;
      notifyListeners();
      return;
    }

    await fetchVoucherTypes(companyUuid: uuid);
  }

  Future<void> fetchVoucherTypes({required String companyUuid}) async {
    if (_voucherTypesStatus == AccountingVoucherTypeStatus.loading) {
      return;
    }

    _voucherTypesStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypesError = null;
    notifyListeners();

    try {
      final voucherTypes = await _repository.fetchVoucherTypes(companyUuid: companyUuid);
      _voucherTypes = voucherTypes;
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load voucher types',
          name: "AccountingVoucherTypeProvider.fetchVoucherTypes.ApiException");
      _voucherTypesStatus = AccountingVoucherTypeStatus.error;
      _voucherTypesError = e.message ?? 'Failed to load voucher types';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.fetchVoucherTypes.Exception");
      _voucherTypesStatus = AccountingVoucherTypeStatus.error;
      _voucherTypesError = 'Network error. Please check your connection and try again.';
    }
  }

  Future<void> createVoucherType({
    required VoucherTypeModel voucherType
  }) async {
    _voucherTypesStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypesError = null;
    notifyListeners();

    try {

      await _repository.createVoucherType(data: voucherType.toJson());
      CustomToast.showToast('Voucher created successfully', type: ToastType.success);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVoucherTypes(companyUuid: selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create voucher type',
          name: "AccountingVoucherTypeProvider.createVoucherType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to create voucher', type: ToastType.error);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.createVoucherType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Map<String, dynamic> _diffVoucherType(VoucherTypeModel originalVoucherType, VoucherTypeModel updatedVoucherType) {
    final diff = <String, dynamic>{};
    if (originalVoucherType.name != updatedVoucherType.name) {
      diff['name'] = updatedVoucherType.name;
    }
    if (originalVoucherType.category != updatedVoucherType.category) {
      diff['category'] = updatedVoucherType.category;
    }
    if (originalVoucherType.defaultCurrencyId != updatedVoucherType.defaultCurrencyId) {
      diff['default_currency_id'] = updatedVoucherType.defaultCurrencyId;
    }
    if (originalVoucherType.requiredFields != updatedVoucherType.requiredFields) {
      diff['required_fields'] = updatedVoucherType.requiredFields;
    }
    if (originalVoucherType.requiredFieldsValues != updatedVoucherType.requiredFieldsValues) {
      diff['required_fields_values'] = updatedVoucherType.requiredFieldsValues;
    }
    return diff;
  }

  Future<void> updateVoucherType({
    required VoucherTypeModel originalVoucherType,
    required VoucherTypeModel updatedVoucherType
  }) async {
    _voucherTypesStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypesError = null;
    notifyListeners();

    try {
      final diff = _diffVoucherType(originalVoucherType, updatedVoucherType);
      if (diff.isEmpty) {
        CustomToast.showToast('No changes to update', type: ToastType.warning);
        _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
        notifyListeners();
        return;
      }
      await _repository.updateVoucherType(voucherUuid: originalVoucherType.id!, data: diff);
      CustomToast.showToast('Voucher updated successfully', type: ToastType.success);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVoucherTypes(companyUuid: _selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update voucher type',
          name: "AccountingVoucherTypeProvider.updateVoucherType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to update voucher', type: ToastType.error);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.updateVoucherType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> deleteVoucherType({required String voucherTypeUuid}) async {
    _voucherTypesStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypesError = null;
    notifyListeners();

    try {
      final message = await _repository.deleteVoucherType(voucherUuid: voucherTypeUuid);
      CustomToast.showToast(message ?? 'Voucher type deleted successfully', type: ToastType.success);
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      await fetchVoucherTypes(companyUuid: _selectedCompanyUuid!);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete voucher type',
          name: "AccountingVoucherTypeProvider.deleteVoucherType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to delete voucher type', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: "AccountingVoucherTypeProvider.deleteVoucherType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
    finally {
      _voucherTypesStatus = AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> fetchVoucherTypesModelHistory({bool force = false}) async {
    if (!force && (_voucherTypeHistoryStatus == AccountingVoucherTypeStatus.loading || _voucherTypeHistoryStatus == AccountingVoucherTypeStatus.loaded)) {
      return;
    }

    _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypeHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _voucherTypesModelHistory = null;
        _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.error;
        _voucherTypeHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchVoucherTypesModelHistory(companyUuid: companyUuid);
      _voucherTypesModelHistory = history;
      final hasAny = history.history.isNotEmpty;
      _voucherTypeHistoryStatus = hasAny ? AccountingVoucherTypeStatus.loaded : AccountingVoucherTypeStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _voucherTypesModelHistory = null;
      _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _voucherTypesModelHistory = null;
      _voucherTypeHistoryStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryError = 'Network error. Please check your connection and try again.';
    }
  }

  List<String> historyYears() {
    final h = _voucherTypesModelHistory;
    if (h == null) return const [];
    return h.history.map((y) => y.year).toList(growable: false);
  }

  int historyCountForYear(String year) {
    final h = _voucherTypesModelHistory;
    if (h == null) return 0;
    try {
      return h.history.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyMonths(String year) {
    final h = _voucherTypesModelHistory;
    if (h == null) return const [];
    try {
      return h.history.firstWhere((y) => y.year == year).months.map((m) => m.month).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForMonth({required String year, required String month}) {
    final h = _voucherTypesModelHistory;
    if (h == null) return 0;
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyDates({required String year, required String month}) {
    final h = _voucherTypesModelHistory;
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
    final h = _voucherTypesModelHistory;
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
    final h = _voucherTypesModelHistory;
    if (h == null) return const [];
    try {
      final y = h.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) {
      return const [];
    }
  }

  Future<void> fetchVoucherTypeHistoryById({required String voucherTypeUuid, bool force = false}) async {
    if (!force && (_voucherTypeHistoryByIdStatus == AccountingVoucherTypeStatus.loading ||
        (_voucherTypeHistoryByIdStatus == AccountingVoucherTypeStatus.loaded && _lastVoucherTypeHistoryById == voucherTypeUuid))) {
      return;
    }

    _lastVoucherTypeHistoryById = voucherTypeUuid;
    _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.loading;
    _voucherTypeHistoryByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchVoucherTypeHistoryById(voucherUuid: voucherTypeUuid);
      _voucherTypeHistoryById = result;
      _voucherTypeHistoryByIdStatus = result.history.isEmpty ? AccountingVoucherTypeStatus.empty : AccountingVoucherTypeStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _voucherTypeHistoryById = null;
      _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _voucherTypeHistoryById = null;
      _voucherTypeHistoryByIdStatus = AccountingVoucherTypeStatus.error;
      _voucherTypeHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}