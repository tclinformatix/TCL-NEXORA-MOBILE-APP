import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/accounting_voucher_management_models.dart';

import '../../models/accounting_config_company_model.dart';
import '../../models/accounting_voucher_type_models.dart';
import '../../models/currency_model.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../utils/api_exception.dart';

class AccountingVoucherDetailsProvider extends ChangeNotifier {
  final AccountingVoucherRepository _repository;

  AccountingVoucherDetailsProvider({
    required AccountingVoucherRepository repository
  }) : _repository = repository;

  bool _canResubmit = false;

  VoucherDetailModel? _voucherDetails;

  AccountingVoucherTypeStatus _utilsStatus = AccountingVoucherTypeStatus.initial;
  AccountingVoucherTypeStatus _voucherStatus = AccountingVoucherTypeStatus.initial;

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

  bool get canResubmit => _canResubmit;

  VoucherDetailModel? get voucherDetails => _voucherDetails;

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
    } catch (e) {
      _voucherStatus = AccountingVoucherTypeStatus.error;
      _voucherError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == AccountingVoucherTypeStatus.loading || _utilsStatus == AccountingVoucherTypeStatus.loaded)) {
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
      VoucherLinesUtilsModel? voucherLinesUtils = utilsFuturesResult[1] as VoucherLinesUtilsModel?;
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
}