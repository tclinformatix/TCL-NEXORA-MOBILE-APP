import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/attendance/attendance_settings_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/attendance_settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

class AttendanceSettingsScreen extends StatefulWidget {
  const AttendanceSettingsScreen({super.key});

  @override
  State<AttendanceSettingsScreen> createState() =>
      _AttendanceSettingsScreenState();
}

class _AttendanceSettingsScreenState extends State<AttendanceSettingsScreen> {
  final TextEditingController _filterCompanySearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AttendanceSettingsProvider>();
      provider.resetDataAndState();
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
    final provider = context.read<AttendanceSettingsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _openCreateModal(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    final result = await showAppSheet<AttendanceSettingsModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AttendanceSettingsFormModal(
        isEdit: false,
        companyId: company.id,
        companyName: company.name,
        trackingMethodChoices: provider.trackingMethodChoices,
        dayChoices: provider.dayChoices,
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<AttendanceSettingsProvider>().createSettings(result);
  }

  Future<void> _openEditModal(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) async {
    final company = provider.selectedCompany;
    final settings = provider.settings;
    if (company == null || settings == null) return;

    final result = await showAppSheet<AttendanceSettingsModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AttendanceSettingsFormModal(
        isEdit: true,
        companyId: company.id,
        companyName: company.name,
        trackingMethodChoices: provider.trackingMethodChoices,
        dayChoices: provider.dayChoices,
        initialSettings: settings,
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<AttendanceSettingsProvider>().updateSettings(result);
  }

  void _confirmDelete(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) {
    showAppDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Attendance Settings',
        subtitle:
            'Are you sure you want to delete the attendance settings for this company?',
        content: Text(
          provider.selectedCompany?.name ?? '',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await context.read<AttendanceSettingsProvider>().deleteSettings();
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> _openLocationModal(
    BuildContext context,
    AttendanceSettingsProvider provider,
    LocationPunchWindowRow row,
  ) async {
    final settings = provider.settings;
    if (settings == null) return;

    final result = await showAppSheet<_LocationPunchWindowResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          LocationPunchWindowFormModal(row: row, companySettings: settings),
    );

    if (result == null || !context.mounted) return;
    await context.read<AttendanceSettingsProvider>().saveLocationPunchWindow(
      row,
      before: result.before,
      after: result.after,
      dayStartTime: result.dayStartTime,
    );
  }

  void _confirmRemoveLocationOverride(
    BuildContext context,
    LocationPunchWindowRow row,
  ) {
    showAppDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Remove Location Override',
        subtitle:
            'This location will use the company punch window again, and its attendance will be recalculated.',
        content: Text(
          row.locationName,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: false,
        onDelete: () async {
          await context
              .read<AttendanceSettingsProvider>()
              .removeLocationPunchWindow(row);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openModelHistoryModal(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.attendanceSettingsModelHistory,
        fallbackModelName: 'Attendance Setting',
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
      builder: (context) => Consumer<AttendanceSettingsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchHistoryById(force: true),
            title: 'Attendance Settings History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.companyName ??
                  provider.selectedCompany?.name ??
                  'Attendance Settings',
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceSettingsProvider>();

    return AppShell(
      currentRoute: AppRoutes.attendanceSettings,
      endDrawer: _buildFilters(),
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Attendance Settings',
                  subtitle: provider.selectedCompany?.name,
                  actions: [
                    IconButton(
                      tooltip: 'Attendance Settings Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),

                if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.attendanceSettings,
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

  Widget? _buildFab(BuildContext context, AttendanceSettingsProvider provider) {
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
              onPressed: () => _confirmDelete(context, provider),
              icon: Icons.delete_rounded,
              color: AppTheme.dangerColor,
              tooltip: 'Delete Settings',
            ),
          if (provider.hasAuditViewModelPermission)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context, provider),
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
              onPressed: () => _openEditModal(context, provider),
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
        onPressed: () => _openCreateModal(context, provider),
        tooltip: 'Configure Attendance Settings',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<AttendanceSettingsProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              children: [
                CompanyFilterDropdown<AttendanceSettingsCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompany?.id,
                  searchController: _filterCompanySearchController,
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

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Attendance Settings.',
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
    AttendanceSettingsProvider provider,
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
                'Unable to Load Attendance Settings',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                provider.settingsError ?? 'Failed to load attendance settings',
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
    AttendanceSettingsProvider provider,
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
                'Initialize Attendance Settings',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Attendance rules, tracking methods, working days, and automatic locking options have not been '
                'configured for this company yet. Set them up now to enable workshifts and attendance tracking.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (provider.hasCreatePermission) ...[
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  label: const Text('Configure Attendance Settings'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _settingsView(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) {
    final settings = provider.settings!;

    final generalCard = InfoCardDetailed(
      icon: Icons.calendar_month_rounded,
      color: AppTheme.primaryColor,
      title: 'General & Shifts',
      rows: [
        InfoRow(
          icon: Icons.access_time_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Standard Work Hours',
          value: '${settings.standardWorkHours.toStringAsFixed(2)} hrs',
        ),
        InfoRow(
          icon: Icons.event_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Week Start Date',
          value:
              settings.weekStartDate >= 0 &&
                  settings.weekStartDate <
                      attendanceSettingsWeekStartDays.length
              ? attendanceSettingsWeekStartDays[settings.weekStartDate]
              : '-',
        ),
        InfoRow(
          icon: Icons.grid_view_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Working Days',
          value: settings.workingDays.isEmpty
              ? 'None'
              : '${settings.workingDays.length} Days (${settings.workingDays.map((e) => provider.dayChoices[e] ?? e).join(', ')})',
        ),
      ],
    );

    final trackingCard = InfoCardDetailed(
      icon: Icons.wifi_tethering_rounded,
      color: Colors.green,
      title: 'Tracking & Access',
      rows: [
        InfoRow(
          icon: Icons.location_on_outlined,
          iconColor: Colors.green,
          label: 'Geolocation Required',
          valueWidget: _StatusBadge(enabled: settings.geolocationRequired),
        ),
        InfoRow(
          icon: Icons.fingerprint_rounded,
          iconColor: Colors.green,
          label: 'Strict Attendance',
          valueWidget: _StatusBadge(enabled: settings.strictAttendance),
        ),
        InfoRow(
          icon: Icons.radar_rounded,
          iconColor: Colors.green,
          label: 'Tracking Methods',
          value: settings.trackingMethods.isEmpty
              ? 'None'
              : settings.trackingMethods
                    .map((e) => provider.trackingMethodChoices[e] ?? e)
                    .join(', '),
        ),
      ],
    );

    final rulesCard = InfoCardDetailed(
      icon: Icons.lock_outline_rounded,
      color: AppTheme.dangerColor,
      title: 'Rules & Control',
      rows: [
        InfoRow(
          icon: Icons.timelapse_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Overtime Enabled',
          valueWidget: _StatusBadge(enabled: settings.overtimeEnabled),
        ),
        InfoRow(
          icon: Icons.lock_clock_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Auto Lock Enabled',
          valueWidget: _StatusBadge(enabled: settings.autoLockEnabled),
        ),
        InfoRow(
          icon: Icons.event_busy_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Lock Day of Month',
          value: 'Day ${settings.lockDayOfMonth}',
        ),
      ],
    );

    final punchCard = InfoCardDetailed(
      icon: Icons.fingerprint_rounded,
      color: Colors.orange,
      title: 'Punch Window',
      rows: [
        InfoRow(
          icon: Icons.login_rounded,
          iconColor: Colors.orange,
          label: 'Before Shift Start',
          value: formatPunchLimit(
            settings.punchBeforeShiftMinutes,
            before: true,
          ),
        ),
        InfoRow(
          icon: Icons.logout_rounded,
          iconColor: Colors.orange,
          label: 'After Shift End',
          value: formatPunchLimit(
            settings.punchAfterShiftMinutes,
            before: false,
          ),
        ),
        InfoRow(
          icon: Icons.wb_sunny_outlined,
          iconColor: Colors.orange,
          label: 'Day Starts At',
          value: settings.dayStartTime,
        ),
      ],
    );

    final locationsCard = _buildLocationsCard(context, provider);

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      sliver: SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 700) {
              return Column(
                spacing: 12,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(child: generalCard),
                      Expanded(child: trackingCard),
                      Expanded(child: rulesCard),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(child: punchCard),
                      Expanded(flex: 2, child: locationsCard),
                    ],
                  ),
                ],
              );
            }
            return Column(
              spacing: 12,
              children: [
                generalCard,
                trackingCard,
                rulesCard,
                punchCard,
                locationsCard,
              ],
            );
          },
        ),
      ),
    );
  }

  /// Per-location punch windows: a location without an override uses the
  /// company's window above.
  Widget _buildLocationsCard(
    BuildContext context,
    AttendanceSettingsProvider provider,
  ) {
    final settings = provider.settings!;
    final textTheme = Theme.of(context).textTheme;

    Widget placeholder(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(child: child),
    );

    final List<Widget> rows;
    switch (provider.locationsStatus) {
      case DataUiStatus.loading || DataUiStatus.initial:
        rows = [placeholder(const CircularProgressIndicator.adaptive())];
      case DataUiStatus.error:
        rows = [
          placeholder(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  provider.locationsError ??
                      'Failed to load location punch windows',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: provider.fetchLocationPunchWindows,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ];
      case DataUiStatus.empty:
        rows = [
          placeholder(
            Text('No locations for this company.', style: textTheme.bodySmall),
          ),
        ];
      default:
        rows = [
          for (final (index, row) in provider.locationRows.indexed) ...[
            if (index > 0) const Divider(height: 1),
            _LocationPunchWindowTile(
              row: row,
              companySettings: settings,
              canEdit: row.override != null
                  ? provider.hasUpdatePermission
                  : provider.hasCreatePermission,
              canRemove: row.override != null && provider.hasDeletePermission,
              busy: provider.locationSaving,
              onEdit: () => _openLocationModal(context, provider, row),
              onRemove: () => _confirmRemoveLocationOverride(context, row),
            ),
          ],
        ];
    }

    return InfoCardDetailed(
      icon: Icons.pin_drop_outlined,
      color: AppTheme.secondaryColor,
      title: 'Punch Window by Location',
      rows: rows,
    );
  }
}

class _LocationPunchWindowTile extends StatelessWidget {
  final LocationPunchWindowRow row;
  final AttendanceSettingsModel companySettings;
  final bool canEdit;
  final bool canRemove;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const _LocationPunchWindowTile({
    required this.row,
    required this.companySettings,
    required this.canEdit,
    required this.canRemove,
    required this.busy,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final override = row.override;
    final before = override != null
        ? override.punchBeforeShiftMinutes
        : companySettings.punchBeforeShiftMinutes;
    final after = override != null
        ? override.punchAfterShiftMinutes
        : companySettings.punchAfterShiftMinutes;
    final dayStart = override != null
        ? override.dayStartTime
        : companySettings.dayStartTime;

    final compactStyle = OutlinedButton.styleFrom(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: Size.zero,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.locationName,
                  style: textTheme.bodySmall?.copyWith(
                    color: textTheme.bodyMedium?.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GenericChip(
                label: override != null
                    ? 'Location override'
                    : 'Company default',
                color: override != null ? Colors.teal : Colors.grey,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${formatPunchLimit(before, before: true)} · '
            '${formatPunchLimit(after, before: false)} · '
            'Day starts $dayStart',
            style: textTheme.labelLarge,
          ),
          if (canEdit || canRemove) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  if (canEdit)
                    OutlinedButton(
                      onPressed: busy ? null : onEdit,
                      style: compactStyle,
                      child: Text(override != null ? 'Edit' : 'Override'),
                    ),
                  if (canRemove)
                    OutlinedButton(
                      onPressed: busy ? null : onRemove,
                      style: compactStyle.copyWith(
                        foregroundColor: const WidgetStatePropertyAll(
                          AppTheme.dangerColor,
                        ),
                      ),
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Info Display Widgets ─────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final bool enabled;

  const _StatusBadge({required this.enabled});

  @override
  Widget build(BuildContext context) {
    final color = enabled ? Colors.green : Colors.grey;

    return GenericChip(label: enabled ? 'Enabled' : 'Disabled', color: color);
  }
}

// ── Create / Edit Form Modal ──────────────────────────────────────────────────

class AttendanceSettingsFormModal extends StatefulWidget {
  final bool isEdit;
  final int companyId;
  final String companyName;
  final Map<String, String> trackingMethodChoices;
  final Map<String, String> dayChoices;
  final AttendanceSettingsModel? initialSettings;

  const AttendanceSettingsFormModal({
    super.key,
    required this.isEdit,
    required this.companyId,
    required this.companyName,
    required this.trackingMethodChoices,
    required this.dayChoices,
    this.initialSettings,
  });

  @override
  State<AttendanceSettingsFormModal> createState() =>
      _AttendanceSettingsFormModalState();
}

class _AttendanceSettingsFormModalState
    extends State<AttendanceSettingsFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _weekStartSearchController = TextEditingController();

  late final TextEditingController _workHoursController;
  late final TextEditingController _lockDayController;
  final GlobalKey _lockDayFieldKey = GlobalKey();

  int _weekStartDate = 0;
  final Set<String> _selectedWorkingDayKeys = {};
  final Set<String> _selectedTrackingMethodKeys = {};

  bool _overtimeEnabled = true;
  bool _geolocationRequired = false;
  bool _strictAttendance = false;
  bool _autoLockEnabled = true;

  int? _punchBefore;
  int? _punchAfter;
  String _dayStartTime = defaultDayStartTime;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSettings;

    _workHoursController = TextEditingController(
      text: (initial?.standardWorkHours ?? 8).toString(),
    );
    _lockDayController = TextEditingController(
      text: (initial?.lockDayOfMonth ?? 1).toString(),
    );

    if (initial != null) {
      _weekStartDate = initial.weekStartDate;
      _overtimeEnabled = initial.overtimeEnabled;
      _geolocationRequired = initial.geolocationRequired;
      _strictAttendance = initial.strictAttendance;
      _autoLockEnabled = initial.autoLockEnabled;
      _punchBefore = initial.punchBeforeShiftMinutes;
      _punchAfter = initial.punchAfterShiftMinutes;
      _dayStartTime = initial.dayStartTime;

      _selectedWorkingDayKeys.addAll(initial.workingDays);
      _selectedTrackingMethodKeys.addAll(initial.trackingMethods);
    }
  }

  @override
  void dispose() {
    _weekStartSearchController.dispose();
    _workHoursController.dispose();
    _lockDayController.dispose();
    super.dispose();
  }

  AttendanceSettingsModel _buildModel() {
    final workingDays = _selectedWorkingDayKeys.toList();
    final trackingMethods = _selectedTrackingMethodKeys.toList();
    final workHours = double.tryParse(_workHoursController.text.trim()) ?? 0;
    final lockDay = int.tryParse(_lockDayController.text.trim()) ?? 1;

    return AttendanceSettingsModel(
      id: widget.initialSettings?.id ?? '',
      company: widget.companyId,
      trackingMethods: trackingMethods,
      workingDays: workingDays,
      standardWorkHours: workHours,
      overtimeEnabled: _overtimeEnabled,
      geolocationRequired: _geolocationRequired,
      strictAttendance: _strictAttendance,
      autoLockEnabled: _autoLockEnabled,
      lockDayOfMonth: lockDay,
      weekStartDate: _weekStartDate,
      punchBeforeShiftMinutes: _punchBefore,
      punchAfterShiftMinutes: _punchAfter,
      dayStartTime: _dayStartTime,
      createdAt: widget.initialSettings?.createdAt,
      updatedAt: widget.initialSettings?.updatedAt,
    );
  }

  void _submit() {
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedWorkingDayKeys.isEmpty) {
      CustomToast.showToast(
        'Please select at least one working day',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedTrackingMethodKeys.isEmpty) {
      CustomToast.showToast(
        'Please select at least one tracking method',
        type: ToastType.warning,
      );
      return;
    }
    final workHours = double.tryParse(_workHoursController.text.trim());
    if (workHours == null || workHours <= 0) {
      CustomToast.showToast(
        'Please enter valid standard work hours',
        type: ToastType.warning,
      );
      return;
    }
    if (_autoLockEnabled) {
      final lockDay = int.tryParse(_lockDayController.text.trim());
      if (lockDay == null || lockDay < 1 || lockDay > 31) {
        CustomToast.showToast(
          'Please enter a valid lock day of month (1-31)',
          type: ToastType.warning,
        );
        return;
      }
    }

    Navigator.pop(context, _buildModel());
  }

  Widget _sectionHeader({required IconData icon, required String title}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.primaryColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEdit
        ? 'Edit Attendance Settings'
        : 'Create Attendance Settings';
    final submitLabel = widget.isEdit ? 'Update Settings' : 'Create Settings';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    ModalHeaderSliverAppBar(
                      icon: widget.isEdit
                          ? Icons.edit_note_rounded
                          : Icons.add_circle_outline_rounded,
                      title: title,
                      onClose: () => Navigator.pop(context),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.only(top: 16),
                      sliver: SliverToBoxAdapter(
                        child: SearchableDropdown(
                          isDense: false,
                          isRequired: true,
                          enabled: false,
                          label: 'Company',
                          defaultValue: widget.companyName,
                          selectedValue: widget.companyName,
                          values: [widget.companyName],
                          onChanged: (_) {},
                        ),
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: Icons.settings_outlined,
                              title: 'General Settings',
                            ),
                            const SizedBox(height: 16),
                            _generalSettingsSection(),

                            const Divider(height: 40),
                            _sectionHeader(
                              icon: Icons.event_note_rounded,
                              title: 'Working Days & Tracking',
                            ),
                            const SizedBox(height: 16),
                            _workingDaysTrackingSection(),

                            const Divider(height: 40),
                            _sectionHeader(
                              icon: Icons.rule_rounded,
                              title: 'Validation & Locking',
                            ),
                            const SizedBox(height: 16),
                            _validationLockingSection(),

                            const Divider(height: 40),
                            _sectionHeader(
                              icon: Icons.fingerprint_rounded,
                              title: 'Punch Window',
                            ),
                            const SizedBox(height: 16),
                            _PunchWindowFields(
                              initialBefore: _punchBefore,
                              initialAfter: _punchAfter,
                              initialDayStartTime: _dayStartTime,
                              onChanged: (before, after, dayStart) {
                                _punchBefore = before;
                                _punchAfter = after;
                                _dayStartTime = dayStart;
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(submitLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _generalSettingsSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final workHoursField = CustomTextFormField(
          isRequired: true,
          label: 'Standard Work Hours',
          hint: 'e.g. 8',
          controller: _workHoursController,
          textInputType: const TextInputType.numberWithOptions(decimal: true),
        );

        final weekStartField = SearchableDropdown(
          isDense: false,
          isRequired: true,
          label: 'Week Start Date',
          defaultValue: 'Select a day',
          selectedValue: attendanceSettingsWeekStartDays[_weekStartDate],
          values: attendanceSettingsWeekStartDays,
          searchController: _weekStartSearchController,
          onChanged: (value) {
            if (value == null) return;
            final index = attendanceSettingsWeekStartDays.indexOf(value);
            if (index < 0) return;
            setState(() => _weekStartDate = index);
            _weekStartSearchController.clear();
          },
        );

        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: workHoursField),
              const SizedBox(width: 16),
              Expanded(child: weekStartField),
            ],
          );
        }

        return Column(
          children: [
            workHoursField,
            const SizedBox(height: 16),
            weekStartField,
          ],
        );
      },
    );
  }

  Widget _workingDaysTrackingSection() {
    final workingDaysBox = _multiSelectBox(
      title: 'Working Days',
      choices: widget.dayChoices,
      selectedKeys: _selectedWorkingDayKeys,
    );

    final trackingMethodsBox = _multiSelectBox(
      title: 'Tracking Methods',
      choices: widget.trackingMethodChoices,
      selectedKeys: _selectedTrackingMethodKeys,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: workingDaysBox),
              const SizedBox(width: 16),
              Expanded(child: trackingMethodsBox),
            ],
          );
        }

        return Column(
          children: [
            workingDaysBox,
            const SizedBox(height: 16),
            trackingMethodsBox,
          ],
        );
      },
    );
  }

  Widget _multiSelectBox({
    required String title,
    required Map<String, String> choices,
    required Set<String> selectedKeys,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 4),
              ...choices.entries.map((entry) {
                final selected = selectedKeys.contains(entry.key);
                return CheckboxListTile(
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: selected,
                  title: Text(entry.value),
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        selectedKeys.add(entry.key);
                      } else {
                        selectedKeys.remove(entry.key);
                      }
                    });
                  },
                );
              }),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );
  }

  Widget _validationLockingSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final switches = [
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _overtimeEnabled,
            onChanged: (value) => setState(() => _overtimeEnabled = value),
            title: const Text('Overtime Enabled'),
          ),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _strictAttendance,
            onChanged: (value) => setState(() => _strictAttendance = value),
            title: const Text('Strict Attendance'),
          ),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _geolocationRequired,
            onChanged: (value) => setState(() => _geolocationRequired = value),
            title: const Text('Geolocation Required'),
          ),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _autoLockEnabled,
            onChanged: (value) {
              setState(() => _autoLockEnabled = value);
              if (value) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final ctx = _lockDayFieldKey.currentContext;
                  if (ctx == null) return;
                  Scrollable.ensureVisible(
                    ctx,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    alignment: 0.5,
                  );
                });
              }
            },
            title: const Text('Auto Lock Enabled'),
          ),
        ];

        Widget switchGrid;
        if (constraints.maxWidth > 600) {
          switchGrid = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: [switches[0], switches[1]])),
              const SizedBox(width: 16),
              Expanded(child: Column(children: [switches[2], switches[3]])),
            ],
          );
        } else {
          switchGrid = Column(children: switches);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            switchGrid,
            if (_autoLockEnabled) ...[
              const SizedBox(height: 16),
              CustomTextFormField(
                key: _lockDayFieldKey,
                isRequired: true,
                label: 'Lock Day of Month',
                hint: 'e.g. 5',
                controller: _lockDayController,
                textInputType: TextInputType.number,
              ),
            ],
          ],
        );
      },
    );
  }
}

// ── Punch Window Fields ───────────────────────────────────────────────────────

/// The three punch-window values, shared by the company form and the
/// per-location override form. Every change is reported through [onChanged];
/// the range check on the limits runs with the surrounding [Form].
class _PunchWindowFields extends StatefulWidget {
  final int? initialBefore;
  final int? initialAfter;
  final String initialDayStartTime;
  final void Function(int? before, int? after, String dayStartTime) onChanged;

  const _PunchWindowFields({
    required this.initialBefore,
    required this.initialAfter,
    required this.initialDayStartTime,
    required this.onChanged,
  });

  @override
  State<_PunchWindowFields> createState() => _PunchWindowFieldsState();
}

class _PunchWindowFieldsState extends State<_PunchWindowFields> {
  late int? _before = widget.initialBefore;
  late int? _after = widget.initialAfter;
  late String _dayStartTime = widget.initialDayStartTime;
  late final TextEditingController _dayStartController = TextEditingController(
    text: widget.initialDayStartTime,
  );

  @override
  void dispose() {
    _dayStartController.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(_before, _after, _dayStartTime);

  Future<void> _pickDayStart() async {
    final parts = _dayStartTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 0,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showAppTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _dayStartTime = text;
      _dayStartController.text = text;
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PunchLimitField(
          label: 'Accept punches before shift start',
          help: 'Punches earlier than this are ignored.',
          initialMinutes: _before,
          onChanged: (value) {
            _before = value;
            _emit();
          },
        ),
        const SizedBox(height: 16),
        _PunchLimitField(
          label: 'Accept punches after shift end',
          help: 'Punches later than this are ignored.',
          initialMinutes: _after,
          onChanged: (value) {
            _after = value;
            _emit();
          },
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          isRequired: true,
          label: 'Day starts at',
          hint: 'Select time',
          controller: _dayStartController,
          isReadOnly: true,
          suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
          onTap: _pickDayStart,
        ),
        const SizedBox(height: 4),
        Text(
          'A punch before this time counts for the previous day. '
          'Night shifts keep their morning check-out either way.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// One punch limit: an "Any time" switch, or a number of minutes (0-1440).
class _PunchLimitField extends StatefulWidget {
  /// Shown when the switch is turned off after being "Any time".
  static const int defaultMinutes = 60;

  final String label;
  final String help;
  final int? initialMinutes;
  final ValueChanged<int?> onChanged;

  const _PunchLimitField({
    required this.label,
    required this.help,
    required this.initialMinutes,
    required this.onChanged,
  });

  @override
  State<_PunchLimitField> createState() => _PunchLimitFieldState();
}

class _PunchLimitFieldState extends State<_PunchLimitField> {
  late bool _anyTime = widget.initialMinutes == null;
  late final TextEditingController _controller = TextEditingController(
    text: (widget.initialMinutes ?? _PunchLimitField.defaultMinutes).toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final minutes = int.tryParse((value ?? '').trim());
    if (minutes == null || minutes < 0 || minutes > maxPunchLimitMinutes) {
      return 'Enter 0 to $maxPunchLimitMinutes minutes';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.labelLarge),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _anyTime,
          title: const Text('Any time'),
          onChanged: (value) {
            setState(() {
              _anyTime = value;
              if (!value && _validate(_controller.text) != null) {
                _controller.text = _PunchLimitField.defaultMinutes.toString();
              }
            });
            widget.onChanged(
              value ? null : int.tryParse(_controller.text.trim()),
            );
          },
        ),
        if (!_anyTime)...[
          const SizedBox(height: 8),
          CustomTextFormField(
            isRequired: true,
            hint: 'Minutes',
            controller: _controller,
            textInputType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            // `suffix` lands in InputDecoration.suffixIcon, which neither
            // centers a bare Text vertically nor pads it from the edge.
            suffix: Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'minutes',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            validator: _validate,
            onChanged: (value) =>
                widget.onChanged(int.tryParse((value ?? '').trim())),
          ),
        ],

        const SizedBox(height: 4),
        Text(widget.help, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}

// ── Location Punch Window Form Modal ──────────────────────────────────────────

class _LocationPunchWindowResult {
  final int? before;
  final int? after;
  final String dayStartTime;

  const _LocationPunchWindowResult({
    required this.before,
    required this.after,
    required this.dayStartTime,
  });
}

/// Sets one location's punch window. Starts from the location's override, or
/// from the company's values when it has none yet.
class LocationPunchWindowFormModal extends StatefulWidget {
  final LocationPunchWindowRow row;
  final AttendanceSettingsModel companySettings;

  const LocationPunchWindowFormModal({
    super.key,
    required this.row,
    required this.companySettings,
  });

  @override
  State<LocationPunchWindowFormModal> createState() =>
      _LocationPunchWindowFormModalState();
}

class _LocationPunchWindowFormModalState
    extends State<LocationPunchWindowFormModal> {
  final _formKey = GlobalKey<FormState>();

  late int? _before;
  late int? _after;
  late String _dayStartTime;

  bool get _isEdit => widget.row.override != null;

  @override
  void initState() {
    super.initState();
    final override = widget.row.override;
    final company = widget.companySettings;
    _before = override != null
        ? override.punchBeforeShiftMinutes
        : company.punchBeforeShiftMinutes;
    _after = override != null
        ? override.punchAfterShiftMinutes
        : company.punchAfterShiftMinutes;
    _dayStartTime = override != null
        ? override.dayStartTime
        : company.dayStartTime;
  }

  void _submit() {
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }
    Navigator.pop(
      context,
      _LocationPunchWindowResult(
        before: _before,
        after: _after,
        dayStartTime: _dayStartTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    ModalHeaderSliverAppBar(
                      icon: Icons.pin_drop_outlined,
                      title: 'Punch Window — ${widget.row.locationName}',
                      onClose: () => Navigator.pop(context),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'These values replace the company\'s punch window for everyone working at this location.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
                            _PunchWindowFields(
                              initialBefore: _before,
                              initialAfter: _after,
                              initialDayStartTime: _dayStartTime,
                              onChanged: (before, after, dayStart) {
                                _before = before;
                                _after = after;
                                _dayStartTime = dayStart;
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      _isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(_isEdit ? 'Update Override' : 'Save Override'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
