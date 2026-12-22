import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/bank_advice_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/bank_advice_widgets.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';
import '../../routes/app_navigation.dart';

/// Bank Advice: every salary advice letter a company has raised.
///
/// Letters are *generated from a payroll run*, never created here — the
/// schedule has to come from what payroll calculated or the letter stops being
/// evidence of it. So this lists, filters, searches (by reference number) and
/// opens; raising one belongs to the run. The app bar's Templates icon opens
/// the layouts the letters are printed from.
class BankAdviceScreen extends StatefulWidget {
  const BankAdviceScreen({super.key});

  @override
  State<BankAdviceScreen> createState() => _BankAdviceScreenState();
}

class _BankAdviceScreenState extends State<BankAdviceScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _companySearchController =
      TextEditingController();
  final TextEditingController _statusSearchController = TextEditingController();
  final TextEditingController _fromController = TextEditingController();
  final TextEditingController _toController = TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<BankAdviceProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        _fromController.text = restored['fromDate'] as String? ?? '';
        _toController.text = restored['toDate'] as String? ?? '';
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _companySearchController.dispose();
    _statusSearchController.dispose();
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BankAdviceProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    if (provider.utilsStatus != DataUiStatus.loaded) {
      await provider.fetchUtils(force: true);
    } else {
      await provider.refresh();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BankAdviceProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BankAdviceProvider>().clearSearch();
  }

  Future<void> _openAdvice(BankAdviceSummary advice) async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.bankAdviceDetails,
      arguments: advice.id,
    );
    if (!mounted) return;
    // Issuing, cancelling or deleting on the letter's page changes this list.
    await context.read<BankAdviceProvider>().refresh();
  }

  void _openTemplates() {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.bankAdviceTemplates,
    );
  }

  // ── Dates ─────────────────────────────────────────────────────────────────

  Future<void> _pickDate({
    required TextEditingController controller,
    required String current,
    required bool isFrom,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    final provider = context.read<BankAdviceProvider>();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current) ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100),
    );
    if (picked == null) return;
    final text = payrollApiDate(picked);
    controller.text = text;
    await provider.setDateRange(
      from: isFrom ? text : null,
      to: isFrom ? null : text,
    );
  }

  void _clearDate(TextEditingController controller, {required bool isFrom}) {
    controller.clear();
    final provider = context.read<BankAdviceProvider>();
    provider.setDateRange(from: isFrom ? '' : null, to: isFrom ? null : '');
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BankAdviceProvider>();

    return AppShell(
      currentRoute: AppRoutes.bankAdvice,
      endDrawer: _buildFilters(),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('bank_advice_list'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Bank Advice',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  if (provider.hasViewPermission &&
                      provider.hasTemplatesPermission)
                    IconButton(
                      tooltip: 'Bank advice templates',
                      onPressed: _openTemplates,
                      icon: const Icon(Icons.description_outlined),
                    ),
                ],
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 8,
                      top: 6,
                    ),
                    child: _searchField(context, provider),
                  ),
                ),
              ),
              ..._statusSlivers(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField(BuildContext context, BankAdviceProvider provider) {
    return CustomTextFormField(
      controller: _searchController,
      hint: 'Search by reference number...',
      prefixIcon: const Icon(Icons.search_rounded),
      suffix: _searchController.text.isNotEmpty
          ? IconButton(
              tooltip: 'Clear',
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded),
            )
          : null,
      suffixIcon: IconButton(
        tooltip: 'Bank Advice Filters',
        onPressed: () => Scaffold.of(context).openEndDrawer(),
        icon: Badge(
          isLabelVisible: provider.activeFilterCount > 0,
          label: Text('${provider.activeFilterCount}'),
          child: const Icon(Icons.filter_alt_rounded),
        ),
      ),
      onChanged: (v) => _onSearchChanged(v ?? ''),
      maxLines: 1,
    );
  }

  List<Widget> _statusSlivers(BankAdviceProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 130),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.bankAdvice,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 130),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the companies',
          message: provider.utilsError ?? 'Failed to load companies',
          action: OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the bank advices',
          message: provider.listError ?? 'Failed to load the bank advices',
          action: OutlinedButton.icon(
            onPressed: provider.fetchAdvices,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [
        PayrollListMessage(
          icon: provider.isFiltered
              ? Icons.search_off_rounded
              : Icons.mail_outline_rounded,
          title: provider.isFiltered ? 'No Results Found' : 'No Bank Advices',
          message: provider.isFiltered
              ? 'No advices match these filters.'
              : 'A bank advice is raised from an approved payroll run, so the '
                    'schedule matches what payroll calculated. None has been '
                    'raised yet.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 6),
        sliver: SliverList.builder(
          itemCount: provider.advices.length,
          itemBuilder: (context, index) {
            final advice = provider.advices[index];
            return BankAdviceCard(
              advice: advice,
              onTap: () => _openAdvice(advice),
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'An advice is raised from an approved payroll run — open the '
                  'run and use Generate Bank Advice, so the schedule matches '
                  'what payroll calculated.',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<BankAdviceProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                provider.resetFilters();
                _companySearchController.clear();
                _statusSearchController.clear();
                _fromController.clear();
                _toController.clear();
                _searchController.clear();
                setState(() {});
              },
              children: [
                // A user without access to the company list sees every
                // company their letters belong to, so there is nothing to pick.
                if (provider.companies.isNotEmpty)
                  CompanyFilterDropdown<ModuleSettingsCompany>(
                    isDense: true,
                    width: filterWidth,
                    items: provider.companies,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: provider.selectedCompanyId,
                    searchController: _companySearchController,
                    filterLocally: true,
                    onChanged: (id) {
                      provider.selectCompany(id as int?);
                      _companySearchController.clear();
                    },
                  ),
                EntityFilterDropdown<({String value, String label})>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: BankAdviceStatus.options,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.statusFilter.isEmpty
                      ? null
                      : provider.statusFilter,
                  searchController: _statusSearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.setStatus((id as String?) ?? '');
                    _statusSearchController.clear();
                  },
                ),
                CustomTextFormField(
                  controller: _fromController,
                  label: 'Date from',
                  hint: 'Select date',
                  isDense: true,
                  isReadOnly: true,
                  suffixIcon: provider.fromDate.isEmpty
                      ? const Icon(Icons.calendar_today_outlined, size: 18)
                      : IconButton(
                          tooltip: 'Clear',
                          onPressed: () =>
                              _clearDate(_fromController, isFrom: true),
                          icon: const Icon(Icons.close_rounded),
                        ),
                  onTap: () => _pickDate(
                    controller: _fromController,
                    current: provider.fromDate,
                    isFrom: true,
                    lastDate: DateTime.tryParse(provider.toDate),
                  ),
                ),
                CustomTextFormField(
                  controller: _toController,
                  label: 'Date to',
                  hint: 'Select date',
                  isDense: true,
                  isReadOnly: true,
                  suffixIcon: provider.toDate.isEmpty
                      ? const Icon(Icons.calendar_today_outlined, size: 18)
                      : IconButton(
                          tooltip: 'Clear',
                          onPressed: () =>
                              _clearDate(_toController, isFrom: false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                  onTap: () => _pickDate(
                    controller: _toController,
                    current: provider.toDate,
                    isFrom: false,
                    firstDate: DateTime.tryParse(provider.fromDate),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
