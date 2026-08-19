import 'package:flutter/material.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/color_utils.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';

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
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

class AttendanceSettingsScreen extends StatefulWidget {
  const AttendanceSettingsScreen({super.key});

  @override
  State<AttendanceSettingsScreen> createState() => _AttendanceSettingsScreenState();
}

class _AttendanceSettingsScreenState extends State<AttendanceSettingsScreen> {
  final TextEditingController _filterCompanySearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AttendanceSettingsProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(context: context, forceRefresh: true);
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

  Future<void> _openCreateModal(BuildContext context, AttendanceSettingsProvider provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    final result = await showModalBottomSheet<AttendanceSettingsModel>(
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

  Future<void> _openEditModal(BuildContext context, AttendanceSettingsProvider provider) async {
    final company = provider.selectedCompany;
    final settings = provider.settings;
    if (company == null || settings == null) return;

    final result = await showModalBottomSheet<AttendanceSettingsModel>(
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

  void _confirmDelete(BuildContext context, AttendanceSettingsProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Attendance Settings',
        subtitle: 'Are you sure you want to delete the attendance settings for this company?',
        content: Text(
          provider.selectedCompany?.name ?? '',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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

  void _openModelHistoryModal(BuildContext context, AttendanceSettingsProvider provider) {
    showModalBottomSheet(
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
    showModalBottomSheet(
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
              provider.historyById?.moduleData?.companyName ?? provider.selectedCompany?.name ?? 'Attendance Settings',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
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
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 3, itemHeight: 180)),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(provider.utilsError ?? 'Failed to load filter data'),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompany == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.settingsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 3, itemHeight: 180)),
                ] else if (provider.settingsStatus == DataUiStatus.error) ...[
                  _settingsErrorView(context, provider),
                ] else if (provider.settingsStatus == DataUiStatus.empty) ...[
                  _noSettingsView(context, provider),
                ] else if (provider.settingsStatus == DataUiStatus.loaded && provider.settings != null) ...[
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
    if (!provider.hasViewPermission || provider.selectedCompany == null) return null;

    if (provider.settingsStatus == DataUiStatus.loaded && provider.settings != null) {
      final canShowFab = provider.hasUpdatePermission ||
          provider.hasDeletePermission ||
          provider.hasAuditViewPermission ||
          provider.hasAuditViewModelPermission;
      if (!canShowFab) return null;

      return ExpandableFab(
        distance: 160,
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

    if (provider.settingsStatus == DataUiStatus.empty && provider.hasCreatePermission) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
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
        double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
        return Consumer<AttendanceSettingsProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies.map((e) => e.name).toList();

            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight, maxWidth: filterWidth),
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
                              const Expanded(child: Text('Filters')),
                              IconButton(
                                onPressed: () => Scaffold.of(context).closeEndDrawer(),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          if (provider.utilsStatus == DataUiStatus.loading) ...[
                            const FiltersListSkeletonLoader(itemCount: 1),
                          ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message: provider.utilsError ?? 'Failed to load filter data',
                              isExpanded: true,
                            ),
                          ] else ...[
                            SearchFilterDropdown(
                              isDense: true,
                              label: 'Company',
                              icon: Icons.apartment_rounded,
                              width: filterWidth,
                              defaultValue: 'Select Company',
                              selectedValue: provider.selectedCompany?.name,
                              values: companyValues,
                              searchController: _filterCompanySearchController,
                              onChanged: (value) {
                                if (value == null) { provider.selectCompany(null); return; }
                                final match = provider.filterCompanies.where((c) => c.name == value).firstOrNull;
                                provider.selectCompany(match?.id);
                                _filterCompanySearchController.clear();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _settingsErrorView(BuildContext context, AttendanceSettingsProvider provider) {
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
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Icon(Icons.warning_rounded, size: 34, color: AppTheme.dangerColor),
              ),
              const SizedBox(height: 20),
              Text(
                'Unable to Load Attendance Settings',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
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

  Widget _noSettingsView(BuildContext context, AttendanceSettingsProvider provider) {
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
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Icon(Icons.settings_suggest_rounded, size: 34, color: AppTheme.primaryColor),
              ),
              const SizedBox(height: 20),
              Text(
                'Initialize Attendance Settings',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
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

  Widget _settingsView(BuildContext context, AttendanceSettingsProvider provider) {
    final settings = provider.settings!;

    final generalCard = _AttendanceInfoCard(
      icon: Icons.calendar_month_rounded,
      color: AppTheme.primaryColor,
      title: 'General & Shifts',
      rows: [
        _InfoRow(
          icon: Icons.access_time_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Standard Work Hours',
          value: '${settings.standardWorkHours.toStringAsFixed(2)} hrs',
        ),
        _InfoRow(
          icon: Icons.event_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Week Start Date',
          value: settings.weekStartDate >= 0 && settings.weekStartDate < attendanceSettingsWeekStartDays.length
              ? attendanceSettingsWeekStartDays[settings.weekStartDate]
              : '-',
        ),
        _InfoRow(
          icon: Icons.grid_view_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Working Days',
          value: settings.workingDays.isEmpty
              ? 'None'
              : '${settings.workingDays.length} Days (${settings.workingDays.map((e) => provider.dayChoices[e] ?? e).join(', ')})',
        ),
      ],
    );

    final trackingCard = _AttendanceInfoCard(
      icon: Icons.wifi_tethering_rounded,
      color: Colors.green,
      title: 'Tracking & Access',
      rows: [
        _InfoRow(
          icon: Icons.location_on_outlined,
          iconColor: Colors.green,
          label: 'Geolocation Required',
          valueWidget: _StatusBadge(enabled: settings.geolocationRequired),
        ),
        _InfoRow(
          icon: Icons.fingerprint_rounded,
          iconColor: Colors.green,
          label: 'Strict Attendance',
          valueWidget: _StatusBadge(enabled: settings.strictAttendance),
        ),
        _InfoRow(
          icon: Icons.radar_rounded,
          iconColor: Colors.green,
          label: 'Tracking Methods',
          value: settings.trackingMethods.isEmpty
              ? 'None'
              : settings.trackingMethods.map((e) => provider.trackingMethodChoices[e] ?? e).join(', '),
        ),
      ],
    );

    final rulesCard = _AttendanceInfoCard(
      icon: Icons.lock_outline_rounded,
      color: AppTheme.dangerColor,
      title: 'Rules & Control',
      rows: [
        _InfoRow(
          icon: Icons.timelapse_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Overtime Enabled',
          valueWidget: _StatusBadge(enabled: settings.overtimeEnabled),
        ),
        _InfoRow(
          icon: Icons.lock_clock_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Auto Lock Enabled',
          valueWidget: _StatusBadge(enabled: settings.autoLockEnabled),
        ),
        _InfoRow(
          icon: Icons.event_busy_rounded,
          iconColor: AppTheme.dangerColor,
          label: 'Lock Day of Month',
          value: 'Day ${settings.lockDayOfMonth}',
        ),
      ],
    );

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      sliver: SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 700) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(child: generalCard),
                  Expanded(child: trackingCard),
                  Expanded(child: rulesCard),
                ],
              );
            }
            return Column(
              spacing: 12,
              children: [
                generalCard,
                trackingCard,
                rulesCard,
              ],
            );
          },
        ),
      ),
    );
  }
}

// ── Info Display Widgets ─────────────────────────────────────────────────────

class _AttendanceInfoCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final List<Widget> rows;

  const _AttendanceInfoCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: color.withAlpha(40),
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final String? value;
  final Widget? valueWidget;

  const _InfoRow({required this.icon, this.iconColor, required this.label, this.value, this.valueWidget});

  @override
  Widget build(BuildContext context) {
    int labelFlex = 1;
    int valueFlex = 1;
    if (valueWidget == null && value != null) {
      int totalLength = label.length + value!.length;
      labelFlex = (1 / (value!.length / totalLength).clamp(0.3, 0.7)).floor();
      valueFlex = (1 / (label.length / totalLength).clamp(0.3, 0.7)).floor();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: iconColor ?? Theme.of(context).textTheme.bodySmall?.color),
          const SizedBox(width: 8),
          Expanded(
            flex: labelFlex,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(width: 12),
          valueWidget ?? Expanded(
            flex: valueFlex,
            child: Align(
              alignment: AlignmentGeometry.centerRight,
              child:
                Text(
                  value ?? '-',
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
            ),
          ),
        ],
      ),
    );
  }
}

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
  State<AttendanceSettingsFormModal> createState() => _AttendanceSettingsFormModalState();
}

class _AttendanceSettingsFormModalState extends State<AttendanceSettingsFormModal> {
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

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSettings;

    _workHoursController = TextEditingController(text: (initial?.standardWorkHours ?? 8).toString());
    _lockDayController = TextEditingController(text: (initial?.lockDayOfMonth ?? 1).toString());

    if (initial != null) {
      _weekStartDate = initial.weekStartDate;
      _overtimeEnabled = initial.overtimeEnabled;
      _geolocationRequired = initial.geolocationRequired;
      _strictAttendance = initial.strictAttendance;
      _autoLockEnabled = initial.autoLockEnabled;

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
      createdAt: widget.initialSettings?.createdAt,
      updatedAt: widget.initialSettings?.updatedAt,
    );
  }

  void _submit() {
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) return;

    if (_selectedWorkingDayKeys.isEmpty) {
      CustomToast.showToast('Please select at least one working day', type: ToastType.warning);
      return;
    }
    if (_selectedTrackingMethodKeys.isEmpty) {
      CustomToast.showToast('Please select at least one tracking method', type: ToastType.warning);
      return;
    }
    final workHours = double.tryParse(_workHoursController.text.trim());
    if (workHours == null || workHours <= 0) {
      CustomToast.showToast('Please enter valid standard work hours', type: ToastType.warning);
      return;
    }
    if (_autoLockEnabled) {
      final lockDay = int.tryParse(_lockDayController.text.trim());
      if (lockDay == null || lockDay < 1 || lockDay > 31) {
        CustomToast.showToast('Please enter a valid lock day of month (1-31)', type: ToastType.warning);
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
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEdit ? 'Edit Attendance Settings' : 'Create Attendance Settings';
    final submitLabel = widget.isEdit ? 'Update Settings' : 'Create Settings';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    ModalHeaderSliverAppBar(
                      icon: widget.isEdit ? Icons.edit_note_rounded : Icons.add_circle_outline_rounded,
                      title: title,
                      onClose: () => Navigator.pop(context),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.only(top: 16),
                      sliver: SliverToBoxAdapter(
                        child: SearchFilterDropdown(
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
                            _sectionHeader(icon: Icons.settings_outlined, title: 'General Settings'),
                            const SizedBox(height: 16),
                            _generalSettingsSection(),

                            const Divider(height: 40),
                            _sectionHeader(icon: Icons.event_note_rounded, title: 'Working Days & Tracking'),
                            const SizedBox(height: 16),
                            _workingDaysTrackingSection(),

                            const Divider(height: 40),
                            _sectionHeader(icon: Icons.rule_rounded, title: 'Validation & Locking'),
                            const SizedBox(height: 16),
                            _validationLockingSection(),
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
                    style: OutlinedButton.styleFrom(shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12))),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(widget.isEdit ? Icons.check_circle_outline_rounded : Icons.save_rounded),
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

        final weekStartField = SearchFilterDropdown(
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
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _overtimeEnabled,
            onChanged: (value) => setState(() => _overtimeEnabled = value),
            title: const Text('Overtime Enabled'),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _strictAttendance,
            onChanged: (value) => setState(() => _strictAttendance = value),
            title: const Text('Strict Attendance'),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _geolocationRequired,
            onChanged: (value) => setState(() => _geolocationRequired = value),
            title: const Text('Geolocation Required'),
          ),
          SwitchListTile(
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
