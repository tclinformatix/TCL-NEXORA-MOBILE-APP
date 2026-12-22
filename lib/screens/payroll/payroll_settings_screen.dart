import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_settings_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import '../../providers/payrollProviders/payroll_settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/payroll_disbursement_modals.dart';
import 'modals/payroll_settings_modals.dart';
import 'utils/payroll_settings_utils.dart';
import '../../routes/app_navigation.dart';

/// Payroll Settings (`payroll-settings`): one record per company, shown as
/// cards like Attendance Settings.
///
/// The web page is two tabs (General, Attendance Pay Rules) with a disbursement
/// form under the General cards. Here the cards are the screen, and the other
/// two are tiles: Attendance Pay Rules (a list screen of its own) above the
/// cards, Disbursement Defaults (a form in a sheet) below them. Both stay
/// reachable for a company whose payroll settings were never initialised, as on
/// the web — disbursement has defaults already in effect.
class PayrollSettingsScreen extends StatefulWidget {
  const PayrollSettingsScreen({super.key});

  @override
  State<PayrollSettingsScreen> createState() => _PayrollSettingsScreenState();
}

class _PayrollSettingsScreenState extends State<PayrollSettingsScreen> {
  final TextEditingController _filterCompanySearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<PayrollSettingsProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _filterCompanySearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<PayrollSettingsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  // ── Sheets, dialogs and navigation ────────────────────────────────────────

  Future<void> _openFormModal(
    BuildContext context,
    PayrollSettingsProvider provider, {
    required bool isEdit,
  }) async {
    final company = provider.selectedCompany;
    final settings = provider.settings;
    if (company == null || (isEdit && settings == null)) return;

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayrollSettingsFormModal(
        isEdit: isEdit,
        companyId: company.id,
        companyName: company.name,
        frequencyChoices: provider.frequencyChoices,
        currencyChoices: provider.currencyChoices,
        exemptionChoices: provider.exemptionChoices,
        initialSettings: isEdit ? settings : null,
      ),
    );

    if (result == null || !context.mounted) return;
    final notifier = context.read<PayrollSettingsProvider>();
    if (isEdit) {
      await notifier.updateSettings(result);
    } else {
      await notifier.createSettings(result);
    }
  }

  void _confirmReset(BuildContext context, PayrollSettingsProvider provider) {
    var busy = false;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Reset Payroll Settings',
        subtitle:
            'This removes the payroll settings of this company, and its '
            'scheduled fiscal-year updates. It goes back to "not configured".',
        content: Text(
          provider.selectedCompany?.name ?? '',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteSettings();
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.payrollSettingsModelHistory,
        fallbackModelName: 'Payroll Settings',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<PayrollSettingsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(force: true),
            title: 'Payroll Settings History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.companyName ??
                  provider.selectedCompany?.name ??
                  'Payroll Settings',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  /// The pay rules list opens on the company this screen is on.
  void _openAttendancePayRules(PayrollSettingsProvider provider) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.attendancePayRules,
      arguments: provider.selectedCompanyId,
    );
  }

  void _openDisbursementDefaults(
    BuildContext context,
    PayrollSettingsProvider provider,
  ) {
    final company = provider.selectedCompany;
    if (company == null) return;

    // Loaded as the sheet opens; the sheet shows its own skeleton meanwhile.
    context.read<PayrollDisbursementSettingsProvider>().load(company.id);
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => PayrollDisbursementDefaultsSheet(
        companyName: company.name,
        canCreate: provider.hasCreatePermission,
        canUpdate: provider.hasUpdatePermission,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollSettingsProvider>();

    return AppShell(
      currentRoute: AppRoutes.payrollSettings,
      endDrawer: _buildFilters(),
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              // The Attendance Pay Rules tile pushes a page with its own
              // AppShell; its permissions reload swaps this body for a spinner,
              // so the offset is kept in the route's PageStorage.
              key: const PageStorageKey('payroll_settings_scroll'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Payroll Settings',
                  subtitle: provider.selectedCompany?.name,
                  actions: [
                    IconButton(
                      tooltip: 'Payroll Settings Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),

                if (provider.permissionStatus == DataUiStatus.initial ||
                    provider.permissionStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 3, itemHeight: 180),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.payrollSettings,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 3, itemHeight: 180),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          provider.utilsError ?? 'Failed to load filter data',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompany == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.settingsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 3, itemHeight: 180),
                  ),
                ] else if (provider.settingsStatus == DataUiStatus.error) ...[
                  _settingsErrorView(context, provider),
                ] else if (provider.settingsStatus == DataUiStatus.empty) ...[
                  _noSettingsView(context, provider),
                ] else if (provider.settingsStatus == DataUiStatus.loaded &&
                    provider.settings != null) ...[
                  _settingsView(context, provider),
                ] else ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, PayrollSettingsProvider provider) {
    if (!provider.hasViewPermission || provider.selectedCompany == null) {
      return null;
    }

    if (provider.settingsStatus == DataUiStatus.loaded &&
        provider.settings != null) {
      final canShowFab =
          provider.hasUpdatePermission ||
          provider.hasDeletePermission ||
          provider.hasAuditViewPermission ||
          provider.hasAuditViewModelPermission;
      if (!canShowFab) return null;

      return ExpandableFab(
        children: [
          if (provider.hasDeletePermission)
            ActionButton(
              onPressed: () => _confirmReset(context, provider),
              icon: Icons.restart_alt_rounded,
              color: AppTheme.dangerColor,
              tooltip: 'Reset Settings',
            ),
          if (provider.hasAuditViewModelPermission)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'Audit History',
            ),
          if (provider.hasAuditViewPermission)
            ActionButton(
              onPressed: () => _openHistoryByIdModal(context),
              icon: Icons.receipt_long_rounded,
              color: Colors.teal,
              tooltip: 'History',
            ),
          if (provider.hasUpdatePermission)
            ActionButton(
              onPressed: () => _openFormModal(context, provider, isEdit: true),
              icon: Icons.edit_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Edit Settings',
            ),
        ],
      );
    }

    if (provider.settingsStatus == DataUiStatus.empty &&
        provider.hasCreatePermission) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _openFormModal(context, provider, isEdit: false),
        tooltip: 'Configure Payroll Settings',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<PayrollSettingsProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              children: [
                CompanyFilterDropdown<PayrollSettingsCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompany?.id,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── States ────────────────────────────────────────────────────────────────

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Payroll Settings.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _settingsErrorView(
    BuildContext context,
    PayrollSettingsProvider provider,
  ) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: ShapeDecoration(
                  color: AppTheme.dangerColor.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Icon(
                  Icons.warning_rounded,
                  size: 34,
                  color: AppTheme.dangerColor,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Unable to Load Payroll Settings',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                provider.settingsError ?? 'Failed to load payroll settings',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => provider.fetchSettings(force: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _noSettingsView(
    BuildContext context,
    PayrollSettingsProvider provider,
  ) {
    final theme = Theme.of(context);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      sliver: SliverToBoxAdapter(
        child: Column(
          spacing: 12,
          children: [
            _attendanceRulesTile(provider),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: ShapeDecoration(
                      color: AppTheme.primaryColor.withAlpha(40),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: const Icon(
                      Icons.settings_suggest_rounded,
                      size: 34,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Initialize Payroll Settings',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Payroll rules, payment dates, tax options, and overtime '
                    'calculations have not been configured for this company '
                    'yet. Set them up now to enable salary processing.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  if (provider.hasCreatePermission) ...[
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () =>
                          _openFormModal(context, provider, isEdit: false),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text('Configure Payroll Settings'),
                    ),
                  ],
                ],
              ),
            ),
            _disbursementTile(context, provider),
          ],
        ),
      ),
    );
  }

  // ── Settings cards ────────────────────────────────────────────────────────

  Widget _attendanceRulesTile(PayrollSettingsProvider provider) {
    return PayrollSettingsNavTile(
      icon: Icons.event_available_rounded,
      color: Colors.teal,
      title: 'Attendance Pay Rules',
      subtitle: 'What a day of each attendance status is worth',
      onTap: () => _openAttendancePayRules(provider),
    );
  }

  Widget _disbursementTile(
    BuildContext context,
    PayrollSettingsProvider provider,
  ) {
    return PayrollSettingsNavTile(
      icon: Icons.account_balance_wallet_outlined,
      color: Colors.indigo,
      title: 'Disbursement Defaults',
      subtitle: 'What the disburse modal opens on',
      onTap: () => _openDisbursementDefaults(context, provider),
    );
  }

  Widget _settingsView(BuildContext context, PayrollSettingsProvider provider) {
    final s = provider.settings!;

    final generalCard = InfoCardDetailed(
      icon: Icons.calendar_month_rounded,
      color: AppTheme.primaryColor,
      title: 'General & Pay Period',
      rows: [
        InfoRow(
          icon: Icons.event_repeat_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Frequency',
          value:
              provider.frequencyChoices[s.payrollFrequency] ??
              s.payrollFrequency,
        ),
        InfoRow(
          icon: Icons.attach_money_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Currency',
          value: s.currency,
        ),
        InfoRow(
          icon: Icons.date_range_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Pay Period',
          value:
              '${formatPayrollDay(s.payPeriodStartDay)} – '
              '${formatPayrollDay(s.payPeriodEndDay)}',
        ),
        InfoRow(
          icon: Icons.event_available_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Pay Date',
          value: formatPayrollDay(s.defaultPaymentDate),
        ),
        InfoRow(
          icon: Icons.access_time_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Month Basis',
          value: s.useFixed30Days ? 'Fixed 30 Days' : 'Actual Days',
        ),
      ],
    );

    final overtimeCard = InfoCardDetailed(
      icon: Icons.timelapse_rounded,
      color: Colors.green,
      title: 'Overtime Settings',
      rows: [
        InfoRow(
          icon: Icons.check_circle_outline_rounded,
          iconColor: Colors.green,
          label: 'Overtime',
          valueWidget: PayrollEnabledBadge(
            enabled: s.overtimeCalculationEnabled,
          ),
        ),
        if (s.overtimeCalculationEnabled) ...[
          InfoRow(
            icon: Icons.alarm_rounded,
            iconColor: Colors.green,
            label: 'Daily Hours',
            value: '${formatPayrollNumber(s.standardWorkingHoursPerDay)} hrs',
          ),
          InfoRow(
            icon: Icons.calculate_outlined,
            iconColor: Colors.green,
            label: 'Multiplier',
            value: '${formatPayrollNumber(s.overtimeMultiplier)}x rate',
          ),
        ],
      ],
    );

    final taxCard = InfoCardDetailed(
      icon: Icons.percent_rounded,
      color: Colors.orange,
      title: 'Tax & Statutory',
      rows: [
        InfoRow(
          icon: Icons.check_circle_outline_rounded,
          iconColor: Colors.orange,
          label: 'Tax Calculation',
          valueWidget: PayrollEnabledBadge(enabled: s.taxCalculationEnabled),
        ),
        if (s.taxCalculationEnabled) ...[
          InfoRow(
            icon: Icons.auto_mode_rounded,
            iconColor: Colors.orange,
            label: 'Auto Tax Calculation',
            valueWidget: PayrollEnabledBadge(enabled: s.autoCalculateTax),
          ),
          if (s.autoCalculateTax)
            InfoRow(
              icon: Icons.rounded_corner_rounded,
              iconColor: Colors.orange,
              label: 'Round Tax',
              valueWidget: PayrollEnabledBadge(enabled: s.roundTax),
            ),
          InfoRow(
            icon: Icons.list_alt_rounded,
            iconColor: Colors.orange,
            label: 'Statutory Deductions',
            valueWidget: PayrollEnabledBadge(
              enabled: s.autoCalculateStatutoryDeductions,
            ),
          ),
        ],
        if (s.hasAutoTax) ...[
          InfoRow(
            icon: Icons.play_circle_outline_rounded,
            iconColor: Colors.orange,
            label: 'Fiscal Start',
            value: formatPayrollDate(s.fiscalStart),
          ),
          InfoRow(
            icon: Icons.stop_circle_outlined,
            iconColor: Colors.orange,
            label: 'Fiscal End',
            value: formatPayrollDate(s.fiscalEnd),
          ),
          InfoRow(
            icon: Icons.shield_outlined,
            iconColor: Colors.orange,
            label: 'Exemption',
            value: capitalizePayrollLabel(
              provider.exemptionChoices[s.exemptionType] ?? s.exemptionType,
            ),
          ),
          InfoRow(
            icon: Icons.paid_rounded,
            iconColor: Colors.orange,
            label: s.exemptionIsPercentage
                ? 'Exemption Rate'
                : 'Exemption Amount',
            value: s.exemptionIsPercentage
                ? '${s.exemptionAmount}%'
                : '${formatPayrollWholeAmount(s.exemptionAmount)} ${s.currency}',
          ),
          InfoRow(
            icon: Icons.percent_rounded,
            iconColor: Colors.orange,
            label: 'Tax Rate',
            value: formatPayrollPercent(s.companyTaxPercentage),
          ),
          InfoRow(
            icon: Icons.local_offer_outlined,
            iconColor: Colors.orange,
            label: 'Rebate',
            value: formatPayrollPercent(s.rebatePercentage),
          ),
        ],
      ],
    );

    final rulesCard = InfoCardDetailed(
      icon: Icons.gavel_rounded,
      color: AppTheme.dangerColor,
      title: 'Rules & Late Penalty',
      rows: [
        InfoRow(
          icon: Icons.remove_circle_outline_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Negative Pay',
          valueWidget: PayrollEnabledBadge(enabled: s.allowNegativePay),
        ),
        InfoRow(
          icon: Icons.toll_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Round to Nearest Cent',
          valueWidget: PayrollEnabledBadge(enabled: s.roundToNearestCent),
        ),
        InfoRow(
          icon: Icons.alarm_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Late Penalty',
          valueWidget: PayrollEnabledBadge(enabled: s.allowLatePenalty),
        ),
        if (s.allowLatePenalty) ...[
          InfoRow(
            icon: Icons.calendar_today_rounded,
            iconColor: AppTheme.dangerColor,
            label: 'Salary Deducted',
            value: formatPayrollDays(s.lateDaysAmount),
          ),
          InfoRow(
            icon: Icons.calendar_view_day_rounded,
            iconColor: AppTheme.dangerColor,
            label: 'Threshold',
            value: formatPayrollDays(s.lateDaysThreshold.toDouble()),
          ),
          InfoRow(
            icon: Icons.percent_rounded,
            iconColor: AppTheme.dangerColor,
            label: 'Rate',
            value: formatPayrollPercent(s.latePenaltyPercentage),
          ),
        ],
      ],
    );

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      sliver: SliverToBoxAdapter(
        child: Column(
          spacing: 12,
          children: [
            _attendanceRulesTile(provider),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 700) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          spacing: 12,
                          children: [generalCard, overtimeCard],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          spacing: 12,
                          children: [taxCard, rulesCard],
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  spacing: 12,
                  children: [generalCard, overtimeCard, taxCard, rulesCard],
                );
              },
            ),
            _disbursementTile(context, provider),
          ],
        ),
      ),
    );
  }
}
