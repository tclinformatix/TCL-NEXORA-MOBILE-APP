import 'package:nexora/app/app_shortcuts.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/accounting/accounting_voucher_management_models.dart';
import '../../models/accounting/accounting_voucher_type_models.dart';
import '../../models/accounting/configuration/accounting_config_fiscal_models.dart';
import '../../models/accounting/configuration/accounting_config_company_model.dart';
import '../../models/accounting/configuration/currency_model.dart';
import '../../models/permission_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/forms/clearable_field_suffix.dart';
import '../../utils/date_formats.dart';

class VoucherManagement extends StatefulWidget {
  const VoucherManagement({super.key});

  static final statusColors = <String, Color>{
    'posted': Colors.green.shade400,
    'submitted': Colors.cyan,
    'reversed': AppTheme.dangerColor,
    'archived': Colors.grey
  };

  @override
  State<VoucherManagement> createState() => _VoucherManagementState();
}

enum VoucherEntryFormMode { create, edit }

class VoucherEntryFormModal extends StatefulWidget {
  final VoucherEntryFormMode mode;
  final VoucherModelBasic? initialVoucher;

  const VoucherEntryFormModal({
    super.key,
    required this.mode,
    this.initialVoucher,
  });

  @override
  State<VoucherEntryFormModal> createState() => _VoucherEntryFormModalState();
}

class _VoucherEntryFormModalState extends State<VoucherEntryFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  AccountingVoucherUtilsModel? _utils;

  AccountingConfigCompanyModel? _selectedCompany;
  VoucherTypeModel? _selectedVoucherType;
  FiscalPeriodModel? _selectedPeriod;
  CurrencyModel? _selectedCurrency;
  DateTime? _selectedDate;

  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _narrationController = TextEditingController();

  bool get _isEdit => widget.mode == VoucherEntryFormMode.edit;

  @override
  void initState() {
    super.initState();

    final initial = widget.initialVoucher;
    _selectedDate = initial?.date ?? DateTime.now().toLocal();
    _dateController.text = DateFormat('dd/MM/yyyy').format(_selectedDate!);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AccountingVoucherManagementProvider>();

      if (_isEdit) {
        final companyUuid = widget.initialVoucher?.companyUuid;
        if (companyUuid != null && companyUuid.isNotEmpty) {
          try {
            _utils = await provider.fetchUtilsForActionModal(companyUuid: companyUuid);
          } catch (_) {}
        }
      } else {
        final companies = provider.companies;
        final firstCompany = companies.isNotEmpty ? companies.first : null;
        if (firstCompany != null) {
          _selectedCompany = firstCompany;
          try {
            _utils = await provider.fetchUtilsForActionModal(companyUuid: firstCompany.id);
          } catch (_) {}
        }
      }

      _hydrateInitialSelections(provider);
      if (!mounted) return;
      setState(() {});
    });
  }

  void _hydrateInitialSelections(AccountingVoucherManagementProvider provider) {
    final utils = _utils;
    if (utils == null) return;

    if (_isEdit) {
      final initial = widget.initialVoucher;
      if (initial == null) return;

      try {
        _selectedCompany = utils.companies.firstWhere((c) => c.id == initial.companyUuid);
      } catch (_) {
        _selectedCompany = null;
      }

      try {
        _selectedVoucherType = utils.companyVoucherTypes.firstWhere((v) => v.id == initial.voucherTypeUuid);
      } catch (_) {
        _selectedVoucherType = null;
      }
    }

    if (_selectedVoucherType != null) {
      _autoSelectCurrency(utils: utils, voucherType: _selectedVoucherType!);
    }

    final initialPeriodUuid = widget.initialVoucher?.periodUuid;
    if (_isEdit && (initialPeriodUuid ?? '').isNotEmpty) {
      _selectedPeriod = _findPeriodByUuid(utils: utils, uuid: initialPeriodUuid!);
    }

    _selectedPeriod ??= _findPeriodForDate(utils: utils, date: _selectedDate);
  }

  FiscalPeriodModel? _findPeriodByUuid({required AccountingVoucherUtilsModel utils, required String uuid}) {
    for (final group in utils.companyFiscalPeriods) {
      final list = group.fiscalPeriods ?? const <FiscalPeriodModel>[];
      for (final p in list) {
        if (p.id == uuid) return p;
      }
    }
    return null;
  }

  FiscalPeriodModel? _findPeriodForDate({required AccountingVoucherUtilsModel utils, required DateTime? date}) {
    if (date == null) return null;
    for (final group in utils.companyFiscalPeriods) {
      final list = group.fiscalPeriods ?? const <FiscalPeriodModel>[];
      for (final p in list) {
        if (!date.isBefore(p.startDate) && !date.isAfter(p.endDate)) {
          return p;
        }
      }
    }
    return null;
  }

  void _autoSelectCurrency({required AccountingVoucherUtilsModel utils, required VoucherTypeModel voucherType}) {
    try {
      _selectedCurrency = utils.companyCurrencies.firstWhere((c) => c.id == voucherType.defaultCurrencyId);
    } catch (_) {
      _selectedCurrency = null;
    }
  }

  Future<void> _pickDate() async {
    final current = _selectedDate ?? DateTime.now();
    final date = await showAppDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (date == null) return;

    setState(() {
      _selectedDate = date;
      _dateController.text = DateFormat('dd/MM/yyyy').format(date);
      final utils = _utils;
      if (utils != null) {
        _selectedPeriod = _findPeriodForDate(utils: utils, date: date) ?? _selectedPeriod;
      }
    });
  }

  List<String> _companyLabels(List<AccountingConfigCompanyModel> companies) {
    return companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()..sort();
  }

  List<String> _voucherTypeLabels(List<VoucherTypeModel> list) {
    return list.where((e) => e.name.isNotEmpty).map((e) => '${e.name} (${e.category})').toList()..sort();
  }

  List<FiscalPeriodModel> _allPeriods(AccountingVoucherUtilsModel utils) {
    final out = <FiscalPeriodModel>[];
    for (final group in utils.companyFiscalPeriods) {
      final list = group.fiscalPeriods;
      if (list != null) out.addAll(list);
    }
    return out;
  }

  String _periodLabel(FiscalPeriodModel p) {
    final f = dateFormat('dd/MM/yyyy');
    return '${p.name} (${f.format(p.startDate)} - ${f.format(p.endDate)})';
  }

  List<String> _periodLabels(AccountingVoucherUtilsModel utils) {
    return _allPeriods(utils).map(_periodLabel).toList();
  }

  FiscalPeriodModel? _periodFromLabel(AccountingVoucherUtilsModel utils, String label) {
    for (final p in _allPeriods(utils)) {
      if (_periodLabel(p) == label) return p;
    }
    return null;
  }

  String? _currencyLabel(CurrencyModel? c) {
    if (c == null) return null;
    return '${c.code} - ${c.name}';
  }

  bool _dateWithinPeriod() {
    final date = _selectedDate;
    final period = _selectedPeriod;
    if (date == null || period == null) return true;
    return !date.isBefore(period.startDate) && !date.isAfter(period.endDate);
  }

  @override
  void dispose() {
    _dateController.dispose();
    _referenceController.dispose();
    _narrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherManagementProvider>();
    final utils = _utils;

    final companies = utils?.companies ?? provider.companies;
    final voucherTypes = utils?.companyVoucherTypes ?? const <VoucherTypeModel>[];
    final periodList = utils != null ? _periodLabels(utils) : const <String>[];
    final currencyValue = _currencyLabel(_selectedCurrency);

    final companyDefault = _selectedCompany?.name ?? (_isEdit ? 'Select Company' : 'Select Company');
    final companySelectedValue = _isEdit ? null : _selectedCompany?.name;

    final voucherDefault = _selectedVoucherType != null
        ? '${_selectedVoucherType!.name} (${_selectedVoucherType!.category})'
        : 'Select Voucher Type';
    final voucherSelectedValue = _isEdit
        ? null
        : (_selectedVoucherType != null ? '${_selectedVoucherType!.name} (${_selectedVoucherType!.category})' : null);

    final periodDefault = _selectedPeriod != null ? _periodLabel(_selectedPeriod!) : 'Select Period';
    final periodSelectedValue = _selectedPeriod != null ? _periodLabel(_selectedPeriod!) : null;

    final canSubmit = (_selectedCompany != null) && (_selectedVoucherType != null) && (_selectedPeriod != null) && _dateWithinPeriod();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _isEdit ? Icons.edit_outlined : Icons.add_circle_outline,
                title: _isEdit ? 'Edit Voucher' : 'Create Voucher',
                onClose: () {
                  Navigator.pop(context);
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    SearchableDropdown(
                      isDense: false,
                      enabled: !_isEdit,
                      label: 'Company',
                      isRequired: true,
                      icon: Icons.apartment_rounded,
                      defaultValue: companyDefault,
                      selectedValue: companySelectedValue,
                      values: !_isEdit ? _companyLabels(companies) : const [],
                      validator: (value) {
                        return _selectedCompany == null ? 'This field is required' : null;
                      },
                      onChanged: (value) async {
                        if (_isEdit) return;
                        if (value == null || value.isEmpty) return;

                        final matches = companies.where((c) => c.name == value).toList();
                        final company = matches.isEmpty ? null : matches.first;
                        if (company == null) return;

                        setState(() {
                          _selectedCompany = company;
                          _selectedVoucherType = null;
                          _selectedPeriod = null;
                          _selectedCurrency = null;
                          _utils = null;
                        });

                        try {
                          final newUtils = await context.read<AccountingVoucherManagementProvider>()
                              .fetchUtilsForActionModal(companyUuid: company.id);
                          if (!mounted) return;
                          setState(() {
                            _utils = newUtils;
                          });
                        } catch (_) {}
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Select a company to load journals, periods, and currencies',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      isDense: false,
                      enabled: !_isEdit && utils != null,
                      label: 'Voucher Type',
                      isRequired: true,
                      icon: Icons.insert_drive_file_rounded,
                      defaultValue: voucherDefault,
                      selectedValue: voucherSelectedValue,
                      values: !_isEdit && utils != null ? _voucherTypeLabels(voucherTypes) : const [],
                      validator: (value) {
                        return _selectedVoucherType == null ? 'This field is required' : null;
                      },
                      onChanged: (value) {
                        if (_isEdit) return;
                        if (value == null || value.isEmpty) return;
                        final parts = value.split('(');
                        final name = parts.isNotEmpty ? parts.first : null;
                        final category = parts.length > 1 ? parts.last.replaceAll(')', '') : null;
                        final matches = voucherTypes.where((v) {
                          return v.name == name?.trim() && v.category == category?.trim();
                        }).toList();
                        final selected = matches.isEmpty ? null : matches.first;
                        if (selected == null) return;
                        setState(() {
                          _selectedVoucherType = selected;
                          if (utils != null) {
                            _autoSelectCurrency(utils: utils, voucherType: selected);
                          }
                        });
                      },
                    ),
                    if (_isEdit) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Company and voucher type cannot be changed after creation',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _dateController,
                      label: 'Date',
                      isRequired: true,
                      isReadOnly: true,
                      suffixIcon: const Icon(Icons.calendar_month_rounded, size: 20),
                      onTap: _pickDate,
                      validator: (value) {
                        if ((_selectedDate == null)) return 'This field is required';
                        if (!_dateWithinPeriod()) return 'Date must be within the selected period';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      isDense: false,
                      enabled: utils != null,
                      label: 'Period',
                      isRequired: true,
                      icon: Icons.access_time_rounded,
                      defaultValue: periodDefault,
                      selectedValue: periodSelectedValue,
                      values: utils != null ? periodList : const [],
                      validator: (value) {
                        if (_selectedPeriod == null) return 'This field is required';
                        if (!_dateWithinPeriod()) return 'Date must be within the selected period';
                        return null;
                      },
                      onChanged: (value) {
                        if (utils == null) return;
                        if (value == null || value.isEmpty) return;
                        setState(() {
                          _selectedPeriod = _periodFromLabel(utils, value);
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      isDense: false,
                      enabled: false,
                      label: 'Currency',
                      isRequired: true,
                      icon: Icons.attach_money_rounded,
                      defaultValue: currencyValue ?? 'Select Voucher Type',
                      selectedValue: null,
                      values: const [],
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Auto-set from voucher type',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _referenceController,
                      label: 'Reference',
                      hint: 'e.g., INV-2024-001',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Narration',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _narrationController,
                      maxLines: 4,
                      style: Theme.of(context).textTheme.bodySmall,
                      decoration: const InputDecoration(
                        hintText: 'Enter description or notes for this entry...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton.icon(
                      onPressed: !canSubmit
                          ? null
                          : () {
                              final ok = _formKey.currentState?.validate() ?? true;
                              if (!ok) return;
                              final company = _selectedCompany;
                              final voucherType = _selectedVoucherType;
                              final period = _selectedPeriod;
                              final date = _selectedDate;
                              if (company == null || voucherType == null || period == null || date == null) return;

                              final payload = <String, dynamic>{
                                if (!_isEdit) 'company': company.id,
                                if (!_isEdit) 'journal': voucherType.id,
                                'date': dateFormat('yyyy-MM-dd').format(date),
                                'period': period.id,
                                if (_referenceController.text.trim().isNotEmpty) 'reference': _referenceController.text.trim(),
                                if (_narrationController.text.trim().isNotEmpty) 'narration': _narrationController.text.trim(),
                              };
                              Navigator.pop(context, payload);
                            },
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_isEdit ? 'Save Voucher' : 'Save Voucher'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoucherManagementState extends State<VoucherManagement> {
  final TextEditingController _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final TextEditingController _filterDateFromController = TextEditingController();
  final TextEditingController _filterDateToController = TextEditingController();

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AccountingVoucherManagementProvider>();
    if (provider.utilsStatus != DataUiStatus.loaded) {
      await provider.fetchUtils(force: true);
    }
    if (!context.mounted) return;

    final Map<String, dynamic>? result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const VoucherEntryFormModal(mode: VoucherEntryFormMode.create),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingVoucherManagementProvider>().createVoucherEntry(data: result);
  }

  Future<void> _openEditModal(BuildContext context, {required VoucherModelBasic existing}) async {
    final Map<String, dynamic>? result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => VoucherEntryFormModal(mode: VoucherEntryFormMode.edit, initialVoucher: existing),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingVoucherManagementProvider>().updateVoucherEntry(voucherUuid: existing.uuid, data: result);
  }

  Future<void> _refresh() async {
    final provider = context.read<AccountingVoucherManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyUuid == null) return;
    await context.read<AccountingVoucherManagementProvider>().fetchVouchers();
  }

  Future<void> _pickStartDate() async {
    final date = await showAppDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );

    if (date == null) return;
    if (!mounted) return;
    _filterDateFromController.text = DateFormat('dd-MM-yyyy').format(date);
    unawaited(context.read<AccountingVoucherManagementProvider>().selectFilterDateFrom(date));
  }

  Future<void> _pickEndDate() async {
    final date = await showAppDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );

    if (date == null) return;
    if (!mounted) return;
    _filterDateToController.text = DateFormat('dd-MM-yyyy').format(date);
    unawaited(context.read<AccountingVoucherManagementProvider>().selectFilterDateTo(date));
  }

  void _onSearch(String? value) {
    context.read<AccountingVoucherManagementProvider>().handleSearch(value);
  }

  @override
  void initState() {
    _searchController.text =
        context.read<AccountingVoucherManagementProvider>().searchQuery ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _refresh();
    });
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _filterDateFromController.dispose();
    _filterDateToController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherManagementProvider>();
    return AppShell(
      currentRoute: AppRoutes.accountingVoucherManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.vouchersStatus == DataUiStatus.loaded
      ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
      ? ExpandableFab(
        children: [
          if (provider.hasAuditViewModelPermission)...[
            ActionButton(
              onPressed: () {
                showAppSheet(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  requestFocus: false,
                  builder: (context) => const AuditHistoryModal(
                    baseEndpoint: ApiEndpoints.accountingJournalEntriesHistory,
                    fallbackModelName: 'Voucher',
                  ),
                );
              },
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Voucher Model History',
            ),
          ],

          if (provider.hasCreatePermission)...[
            ActionButton(
              onPressed: () {
                _openCreateModal(context);
              },
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Voucher',
            ),
          ],
        ],
      ) : null
      : provider.hasCreatePermission
      ? FloatingActionButton(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          onPressed: () {
            _openCreateModal(context);
          },
          tooltip: 'Create Voucher',
          child: const Icon(Icons.add_rounded),
      ) : null,
      child: ScreenActions(
        onRefresh: _refresh,
        onNew: provider.hasCreatePermission ? () => _openCreateModal(context) : null,
        searchFocusNode: _searchFocus,
        searchController: _searchController,
        child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () {
              return _refresh();
            },
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Voucher Management',
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                      child: CustomTextFormField(
                        controller: _searchController,
                        focusNode: _searchFocus,
                        hint: "Search Voucher No, Voucher type...",
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty ? IconButton(
                          tooltip: 'Clear',
                          onPressed: () {
                            _searchController.clear();
                            _onSearch(null);
                          },
                          icon: const Icon(Icons.close_rounded),
                        ) : null,
                        suffixIcon: IconButton(
                          tooltip: 'Voucher Filters',
                          onPressed: () {
                            Scaffold.of(context).openEndDrawer();
                          },
                          icon: Badge(
                            isLabelVisible: provider.activeFilterCount > 0,
                            label: Text('${provider.activeFilterCount}'),
                            child: const Icon(Icons.filter_alt_rounded),
                          ),
                        ),
                        onFieldSubmitted: _onSearch,
                        maxLines: 1
                      ),
                    ),
                  ),
                ),

                !provider.hasViewPermission ?
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.voucherManagement,
                      PermissionAction.view
                    )
                  ),
                ) :
                provider.vouchersStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading
                ? const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 80))
                : provider.vouchersStatus == DataUiStatus.error
                ? SliverFillRemaining(child: Center(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(provider.vouchersError ?? 'Failed to load currencies'),
                )))
                : provider.selectedCompanyUuid == null
                ? _noCompanySelectedView()
                : provider.vouchersStatus == DataUiStatus.empty || provider.vouchers.isEmpty
                ? _noVouchersView()
                : provider.vouchersStatus == DataUiStatus.initial ? const SizedBox.shrink()
                : _buildVouchersView(provider.vouchers),
              ]),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No Company Selected.\nSelect Company to load Entries.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        )
    );
  }

  Widget _noVouchersView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.book_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Entries Found for the selected filters',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  _openCreateModal(context);
                },
                icon: const Icon(Icons.add),
                label: const Text('Create Voucher'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVouchersView(List<VoucherModelBasic> vouchers) {
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemBuilder: (context, index) {
            final voucher = vouchers[index];
            return VoucherCard(voucher: voucher);
          },
          itemCount: vouchers.length,
        ),
        PagedListFooter(list: context.read<AccountingVoucherManagementProvider>().list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<AccountingVoucherManagementProvider>(
          builder: (context, provider, _) {
            final companyValues =
                provider.companies
                    .map((e) => e.name)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();

            final voucherTypeValues =
                provider.companyVoucherTypes
                    .where((e) => e.name.isNotEmpty)
                    .map((e) => "${e.name} (${e.category})")
                    .toList(growable: false)
                  ..sort();

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight,
                maxWidth: filterWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding: const EdgeInsetsGeometry.only(top: 30),
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Expanded(child: Text("Filters")),

                              IconButton(
                                tooltip: 'Close',
                                onPressed: () {
                                  Scaffold.of(context).closeEndDrawer();
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (provider.utilsStatus ==
                      DataUiStatus.loading) ...[
                    const FiltersListSkeletonLoader(itemCount: 1),
                  ] else if (provider.utilsStatus ==
                      DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message:
                          provider.utilsError ??
                          'Failed to load company filter data',
                      isExpanded: true,
                    ),
                  ] else if (provider.utilsStatus ==
                      DataUiStatus.loaded) ...[
                    SearchableDropdown(
                      isDense: false,
                      label: 'Company',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Companies',
                      selectedValue: provider.selectedCompany?.name,
                      values: companyValues,
                      onChanged: (value) {
                        if (value == null || value == 'All Companies') {
                          provider.clearFilters();
                          return;
                        }

                        final matches = provider.companies
                            .where((c) => c.name == value)
                            .toList();
                        provider.selectCompany(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchableDropdown(
                      isDense: false,
                      label: 'Voucher Type',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Voucher Types',
                      enabled: provider.selectedCompanyUuid != null,
                      selectedValue: provider.selectedVoucherType != null
                      ? "${provider.selectedVoucherType?.name} (${provider.selectedVoucherType?.category})"
                      : null,
                      values: voucherTypeValues,
                      onChanged: (value) {
                        if (value == null || value == 'All Companies') {
                          provider.selectVoucherType(null);
                          return;
                        }

                        final parts = value.split('(');
                        final name = parts.isNotEmpty ? parts.first : null;
                        final category = parts.length > 1 ? parts.last.replaceAll(')', '') : null;
                        final matches = provider.companyVoucherTypes
                            .where((c) {
                              return c.name == name?.trim() && c.category == category?.trim();
                            })
                            .toList(growable: false);
                        provider.selectVoucherType(
                          matches.isEmpty ? null : matches.first.id,
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _filterDateFromController,
                      label: 'Date From',
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: ClearableFieldSuffix(
                        onClear: provider.selectedDateFrom == null
                            ? null
                            : () {
                                _filterDateFromController.clear();
                                provider.selectFilterDateFrom(null);
                              },
                        icon: const Icon(Icons.calendar_month_rounded, size: 20),
                      ),
                      onTap: () async {
                        unawaited(_pickStartDate());
                      }
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      controller: _filterDateToController,
                      label: 'Date To',
                      hint: 'dd-mm-yyyy',
                      isReadOnly: true,
                      suffixIcon: ClearableFieldSuffix(
                        onClear: provider.selectedDateTo == null
                            ? null
                            : () {
                                _filterDateToController.clear();
                                provider.selectFilterDateTo(null);
                              },
                        icon: const Icon(Icons.calendar_month_rounded, size: 20),
                      ),
                      onTap: () async {
                        unawaited(_pickEndDate());
                      }
                    ),

                    const SizedBox(height: 16),

                    SearchableDropdown(
                      isDense: false,
                      label: 'Status',
                      icon: Icons.apartment_rounded,
                      width: filterWidth,
                      defaultValue: 'All Status',
                      enabled: provider.selectedCompanyUuid != null,
                      selectedValue: provider.selectedVoucherStatus,
                      values: provider.companyVoucherStatuses,
                      onChanged: (value) {
                        if (value == null || value == 'All Status') {
                          provider.selectVoucherStatus(null);
                          return;
                        }
                        provider.selectVoucherStatus(value);
                      }
                    ),
                  ] else ...[
                    const SizedBox.shrink(),
                  ],

                  const Divider(height: 40),

                  if (provider.selectedCompanyUuid != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton(
                        onPressed: () {
                          provider.clearFilters();
                          _searchController.clear();
                          _filterDateFromController.clear();
                          _filterDateToController.clear();
                        },
                        child: const Text('Clear All'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class VoucherCard extends StatelessWidget {
  final VoucherModelBasic voucher;
  const VoucherCard({super.key, required this.voucher});

  Future<void> _openEditModal(BuildContext context) async {
    final state = context.findAncestorStateOfType<_VoucherManagementState>();
    await state?._openEditModal(context, existing: voucher);
  }

  Future<void> _exportVoucher(BuildContext context) async {
    await context.read<AccountingVoucherManagementProvider>().exportVoucherPdf(
      voucherUuid: voucher.uuid,
      voucherNumber: voucher.voucherNumber,
    );
  }

  @override
  Widget build(BuildContext context) {
    final actions = <PopupMenuEntry>[

      if (context.select<AccountingVoucherManagementProvider, bool>(
        (provider) => provider.hasEditPermission
      ) && voucher.status == 'DRAFT')...[
        PopupMenuItem(
          onTap: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              _openEditModal(context);
            });
          },
          child: const Text("Edit Entry"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
        (provider) => provider.hasSubmitPermission
      ) && voucher.status == 'DRAFT' && !voucher.canBeResubmitted)...[
        PopupMenuItem(
          onTap: () async {
            await showAppDialog(
                context: context,
                builder: (context) {
                  return ActionConfirmationDialog(
                    icon: Icons.check_circle_outline_rounded,
                    primaryColor: Colors.green,
                    title: 'Confirm Submit',
                    subtitle: "Post voucher \"${voucher.voucherNumber}\"?",
                    content: Text(
                        voucher.voucherNumber,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold
                        )
                    ),
                    isContentBoxed: true,
                    isIrreversible: true,
                    onConfirm: () async {
                      await context.read<AccountingVoucherManagementProvider>().submitVoucher(voucherUuid: voucher.uuid);
                    },
                  );
                }
            );
          },
          child: const Text("Submit Entry"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasDeletePermission
      ) && (voucher.status == 'DRAFT' || voucher.status == 'SUBMITTED'
          || voucher.status == 'RESUBMITTED'))...[
        PopupMenuItem(
          onTap: () async {
            await showAppDialog(
              context: context,
              builder: (context) {
                return DeleteDialog(
                  title: 'Delete Voucher Management',
                  subtitle: "Are you sure you want to delete this voucher entry?",
                  content: Text(
                    voucher.voucherNumber,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold
                    )
                  ),
                  isIrreversible: true,
                  onDelete: () async {
                    await context.read<AccountingVoucherManagementProvider>().archiveVoucherEntry(voucher.uuid);
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                );
              }
            );
          },
          child: const Text("Delete Entry"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasExportPermission
      ))...[
        PopupMenuItem(
          onTap: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              _exportVoucher(context);
            });
          },
          child: const Text("Export Voucher"),
        ),
      ],

      if (context.select<AccountingVoucherManagementProvider, bool>(
              (provider) => provider.hasAuditViewPermission
      ) && context.read<AccountingVoucherManagementProvider>().voucherHistoryById != null)...[
        PopupMenuItem(
          onTap: () {
            showAppSheet(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (context) => Consumer<AccountingVoucherManagementProvider>(
                builder: (context, provider, _) {
                  return AuditHistoryByIdModal(
                    fetchAuditHistory: () => provider.fetchVoucherHistoryById(
                      voucherUuid: voucher.uuid,
                      force: true
                    ),
                    title: 'Voucher Management History',
                    moduleHeaderWidget: _voucherHeader(context, voucher),
                    data: provider.voucherHistoryById!,
                    status: provider.voucherHistoryByIdStatus,
                    error: provider.voucherHistoryByIdError,
                  );
                }
              ),
            );
          },
          child: const Text("Audit History"),
        ),
      ],
    ];
    return InkWell(
      onTap: () {
        Navigator.pushNamed(context, AppRoutes.accountingVoucherDetails, arguments: voucher.uuid);
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        GenericChip(
                          label: "# ${voucher.voucherNumber}",
                          labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold
                          ),
                          color: Colors.blueGrey,
                        ),
                        SolidColorChip(
                          label: voucher.status,
                          labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold
                          ),
                          color: VoucherManagement.statusColors[voucher.status.toLowerCase()] ?? AppTheme.secondaryColor
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton(
                    padding: EdgeInsets.zero,
                    itemBuilder: (context) => actions
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.start,
                      alignment: WrapAlignment.start,
                      spacing: 50,
                      runSpacing: 4,
                      children: [
                        TitleValueText(
                          title: 'Date',
                          value: dateFormat('dd-MM-yyyy').format(voucher.date),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        TitleValueText(
                          title: 'Period',
                          value: voucher.periodName,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        TitleValueText(
                          title: 'Type',
                          value: voucher.voucherTypeName,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),


              const SizedBox(height: 8),

              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Debit',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            voucher.totalDebit.toStringAsFixed(2),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold
                            ),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(width: 12,),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Credit',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            voucher.totalCredit.toStringAsFixed(2),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      )
    );
  }

  Widget _voucherHeader(BuildContext context, VoucherModelBasic voucher) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            GenericChip(
              label: "# ${voucher.voucherNumber}",
              labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold
              ),
              color: Colors.blueGrey,
            ),
            SolidColorChip(
                label: voucher.status,
                labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold
                ),
                color: VoucherManagement.statusColors[voucher.status.toLowerCase()] ?? AppTheme.primaryColor
            ),
          ],
        ),
        Text(voucher.voucherTypeName)
      ],
    );
  }

}
