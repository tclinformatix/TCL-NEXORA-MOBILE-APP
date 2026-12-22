import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/attendance/holiday_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/attendanceProviders/company_holiday_details_provider.dart';
import '../../providers/attendanceProviders/company_holiday_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'holiday_screen.dart' show formatHolidayDate, formatHolidayDateTime;
import 'modals/holiday_modals.dart';

class CompanyHolidayDetailsScreen extends StatefulWidget {
  final int holidayId;

  const CompanyHolidayDetailsScreen({super.key, required this.holidayId});

  @override
  State<CompanyHolidayDetailsScreen> createState() =>
      _CompanyHolidayDetailsScreenState();
}

class _CompanyHolidayDetailsScreenState
    extends State<CompanyHolidayDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<CompanyHolidayDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.holidayId, force: true);
  }

  Future<void> _edit(CompanyHolidayDetailModel details) async {
    final provider = context.read<CompanyHolidayDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyHolidayFormModal(initialData: details),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateHoliday(widget.holidayId, result);
    if (!mounted || !success) return;
    unawaited(
      context.read<CompanyHolidayProvider>().fetchHolidays(silent: true),
    );
  }

  void _delete(CompanyHolidayDetailModel details) {
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Holiday',
        subtitle: 'Are you sure you want to delete this holiday?',
        content: Text(
          details.name,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final detailsProvider = context.read<CompanyHolidayDetailsProvider>();
          final listProvider = context.read<CompanyHolidayProvider>();
          final success = await detailsProvider.deleteHoliday(widget.holidayId);
          if (!mounted || !success) return;
          await listProvider.fetchHolidays(silent: true);
          if (!mounted) return;
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _history() {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyHolidayDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistory(widget.holidayId, force: true),
          title: 'Company Holiday History',
          moduleHeaderWidget: Text(
            provider.history?.moduleData?.name ??
                provider.details?.name ??
                'Company Holiday',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyHolidayDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _basicScaffold(const Center(child: CircularProgressIndicator()));
    }
    if (!provider.hasViewPermission) {
      return _basicScaffold(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.companyHoliday,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      floatingActionButton: _fab(provider),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => provider.fetchDetails(widget.holidayId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                ),
                title: 'Company Holiday Details',
                subtitle: provider.details?.name,
              ),
              if (provider.detailsStatus == DataUiStatus.loading ||
                  provider.detailsStatus == DataUiStatus.initial)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 5, itemHeight: 115),
                )
              else if (provider.detailsStatus == DataUiStatus.error)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        provider.detailsError ??
                            'Failed to load holiday details',
                      ),
                    ),
                  ),
                )
              else if (provider.details case final details?)
                SliverList.list(
                  children: [
                    _scheduleCard(details),
                    _recurrenceCard(details),
                    _auditCard(details),
                    const SizedBox(height: 88),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Scaffold _basicScaffold(Widget body) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
        ),
      ),
      body: body,
    );
  }

  Widget? _fab(CompanyHolidayDetailsProvider provider) {
    final details = provider.details;
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: _history,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _delete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Company Holiday',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _edit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Company Holiday',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  Widget _scheduleCard(CompanyHolidayDetailModel details) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.event_available_rounded,
      color: AppTheme.primaryColor,
      title: 'Holiday Schedule',
      rows: [
        InfoRow(
          icon: Icons.title_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Name',
          value: details.name,
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Company',
          value: details.companyName,
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Location',
          value: details.locationName,
        ),
        InfoRow(
          icon: Icons.date_range_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Date Range',
          value:
              '${formatHolidayDate(details.date)} – ${formatHolidayDate(details.endDate)}',
        ),
        InfoRow(
          icon: Icons.notes_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Description',
          value: details.description.isEmpty ? 'None' : details.description,
        ),
      ],
    );
  }

  Widget _recurrenceCard(CompanyHolidayDetailModel details) {
    final interval = details.isRecurringWeekly
        ? details.recurringWeekly
        : details.isRecurringMonthly
        ? details.recurringMonthly
        : details.isRecurringYearly
        ? details.recurringYearly
        : 0;
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.repeat_rounded,
      color: Colors.deepPurple,
      title: 'Recurrence',
      rows: [
        InfoRow(
          icon: Icons.event_repeat_outlined,
          iconColor: Colors.deepPurple,
          label: 'Type',
          value: details.recurrenceDisplay.isEmpty
              ? 'Not recurring'
              : details.recurrenceDisplay,
        ),
        if (interval > 0)
          InfoRow(
            icon: Icons.numbers_rounded,
            iconColor: Colors.deepPurple,
            label: 'Repeat Every',
            value: interval.toString(),
          ),
        if (details.isRecurringWeekly)
          InfoRow(
            icon: Icons.event_busy_outlined,
            iconColor: Colors.deepPurple,
            label: 'Non-working Day',
            value: details.nonWorkingDays ?? 'None',
          ),
      ],
    );
  }

  Widget _auditCard(CompanyHolidayDetailModel details) {
    String user(HolidayUserDetailsModel? value) {
      if (value == null || value.name.isEmpty) return 'N/A';
      return value.employeeId.isEmpty
          ? value.name
          : '${value.name} (${value.employeeId})';
    }

    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.manage_history_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_outlined,
          iconColor: Colors.blueGrey,
          label: 'Created By',
          value: user(details.createdBy),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Created At',
          value: formatHolidayDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Updated By',
          value: user(details.updatedBy),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          iconColor: Colors.blueGrey,
          label: 'Updated At',
          value: formatHolidayDateTime(details.updatedAt),
        ),
      ],
    );
  }
}
