import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/businessCompany/employee_id_settings_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/employee_id_settings_details_provider.dart';
import '../../providers/businessCompanyProviders/employee_id_settings_provider.dart';
import '../../providers/businessCompanyProviders/employee_id_tools_provider.dart';
import '../../repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/employee_id_settings_modals.dart';
import 'modals/employee_id_settings_tool_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/employee_id_settings_utils.dart';
import 'utils/employee_id_tools_widgets.dart';

/// One company's employee ID settings, from `{pk}/details/`: the format and the
/// numbering rules, a sandbox to try them out, a sample ID per location, and the
/// housekeeping checks (validate the rules, sync the sequences) — with edit,
/// delete and audit history as the floating actions (each gated on its own
/// permission) and the sequence analysis in the app bar.
class EmployeeIdSettingsDetailsScreen extends StatefulWidget {
  final int settingsId;

  const EmployeeIdSettingsDetailsScreen({super.key, required this.settingsId});

  @override
  State<EmployeeIdSettingsDetailsScreen> createState() =>
      _EmployeeIdSettingsDetailsScreenState();
}

class _EmployeeIdSettingsDetailsScreenState
    extends State<EmployeeIdSettingsDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<EmployeeIdSettingsDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.settingsId),
      // Only an edit needs the choice lists.
      if (provider.hasUpdatePermission) provider.fetchOptions(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back. (Not
  /// when the list was never opened, e.g. this page was reached directly: it has
  /// no company to ask for.)
  Future<void> _refreshList() {
    final list = context.read<EmployeeIdSettingsProvider>();
    if (list.listStatus == DataUiStatus.initial) return Future.value();
    return list.refreshList();
  }

  Future<void> _openEdit(EmployeeIdSettingsDetailModel details) async {
    final provider = context.read<EmployeeIdSettingsDetailsProvider>();
    final result = await showAppSheet<EmployeeIdSettingsFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeIdSettingsFormModal(
        initial: details,
        idFormats: provider.idFormats,
        paddingTypes: provider.paddingTypes,
        caseFormats: provider.caseFormats,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateSettings(widget.settingsId, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(EmployeeIdSettingsDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Employee ID Settings',
        subtitle:
            'Are you sure you want to delete these employee ID settings? The '
            'company cannot generate employee IDs until new settings are '
            'created.',
        content: Text(
          details.companyName,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          final success = await context
              .read<EmployeeIdSettingsDetailsProvider>()
              .deleteSettings(widget.settingsId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(EmployeeIdSettingsDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeIdSettingsDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.settingsId, force: true),
          title: 'Employee ID Settings History',
          moduleHeaderWidget: Text(
            details.companyName,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _openAnalysis(EmployeeIdSettingsDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeIdAnalysisModal(setting: details),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeIdSettingsDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _loadingShell();
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.employeeIdSettings,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              provider.fetchDetails(widget.settingsId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Employee ID Settings',
                subtitle: details?.companyName,
                actions: details == null
                    ? null
                    : buildDetailsAppBarActions(
                        actions: [
                          DetailsBarAction(
                            label: 'Analyze Sequences',
                            icon: Icons.insights_rounded,
                            onPressed: () => _openAnalysis(details),
                          ),
                        ],
                      ),
              ),
              ..._body(provider, details),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loadingShell() {
    return Scaffold(
      appBar: AppBar(leading: _backButton()),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _backButton() {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }

  List<Widget> _body(
    EmployeeIdSettingsDetailsProvider provider,
    EmployeeIdSettingsDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 3, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) {
      return [_message('No employee ID settings found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _formatCard(details),
            const SizedBox(height: 12),
            _numberingCard(details),
            const SizedBox(height: 12),
            _SandboxCard(
              // A new instance whenever the record changes (an edit), so the
              // old selection and results never describe the old rules.
              key: ValueKey(
                'sandbox-${details.id}-${details.updatedAt?.toIso8601String()}',
              ),
              details: details,
              canGenerate: provider.hasGeneratePermission,
            ),
            if (details.combinationsPreview.isNotEmpty) ...[
              const SizedBox(height: 12),
              _combinationsCard(details),
            ],
            if (provider.hasUpdatePermission) ...[
              const SizedBox(height: 12),
              _diagnosticsCard(provider),
            ],
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  static String _orDash(String value) => value.trim().isEmpty ? '—' : value;

  /// `InfoRow` puts its `valueWidget` straight into a `Row`, so a wide chip or
  /// long text would squeeze the label to nothing; this gives it a flexible,
  /// right-aligned slot that wraps instead.
  Widget _valueSlot(Widget child) => Expanded(
    child: Align(alignment: Alignment.centerRight, child: child),
  );

  Widget _monoValue(String text) => _valueSlot(
    SelectableText(
      text,
      textAlign: TextAlign.end,
      style: employeeIdTextStyle(
        context,
        base: Theme.of(context).textTheme.labelLarge,
      ),
    ),
  );

  Widget _formatCard(EmployeeIdSettingsDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.pin_outlined,
      color: AppTheme.secondaryColor,
      title: 'ID Format',
      rows: [
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Company',
          value: _orDash(details.companyName),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Company Prefix',
          value: details.companyPrefix.isEmpty ? '—' : null,
          valueWidget: details.companyPrefix.isEmpty
              ? null
              : _monoValue(details.companyPrefix),
        ),
        InfoRow(
          icon: Icons.view_list_outlined,
          label: 'Format',
          value: _orDash(details.idFormatDisplay),
        ),
        InfoRow(
          icon: Icons.code_rounded,
          label: 'Format Template',
          value: details.idFormat.isEmpty ? '—' : null,
          valueWidget: details.idFormat.isEmpty
              ? null
              : _monoValue(details.idFormat),
        ),
        InfoRow(
          icon: Icons.layers_outlined,
          label: 'Prefixes Included',
          // Each prefix in use is its own chip, wrapping onto further lines.
          valueWidget: _valueSlot(
            Align(
              alignment: Alignment.centerRight,
              child: EmployeePrefixChips(
                prefixes: details.enabledPrefixes,
                isRightAlign: true,
              ),
            ),
          ),
        ),
        InfoRow(
          icon: Icons.text_fields_rounded,
          label: 'Prefix Case',
          valueWidget: _valueSlot(EmployeeIdCaseChip(label: details.caseLabel)),
        ),
        InfoRow(
          icon: Icons.horizontal_rule_rounded,
          label: 'Separator',
          value: details.separator.isEmpty ? 'None' : '"${details.separator}"',
        ),
        InfoRow(
          icon: Icons.auto_fix_high_rounded,
          label: 'Sample ID',
          value: details.samplePreview.isEmpty ? '—' : null,
          valueWidget: details.samplePreview.isEmpty
              ? null
              : _monoValue(details.samplePreview),
        ),
      ],
    );
  }

  Widget _numberingCard(EmployeeIdSettingsDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.format_list_numbered_rounded,
      color: AppTheme.primaryColor,
      title: 'Numbering & Rules',
      rows: [
        InfoRow(
          icon: Icons.straighten_rounded,
          label: 'Numeric Length',
          value: '${details.idLength} digits',
        ),
        InfoRow(
          icon: Icons.format_align_right_rounded,
          label: 'Padding Style',
          value: _orDash(details.paddingLabel),
        ),
        InfoRow(
          icon: Icons.flag_circle_outlined,
          label: 'Starting Number',
          value: '#${details.startingNumber}',
        ),
        InfoRow(
          icon: Icons.manage_search_rounded,
          label: 'Analyze Existing IDs',
          value: details.analyzeExistingIds ? 'Enabled' : 'Disabled',
        ),
        InfoRow(
          icon: Icons.content_copy_rounded,
          label: 'Duplicate IDs',
          value: details.allowDuplicates ? 'Allowed' : 'Not allowed',
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Company Locations',
          value: '${details.locationsCount}',
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Company Departments',
          value: '${details.departmentsCount}',
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: _valueSlot(
            EmployeeIdSettingsStatusChip(isActive: details.isActive),
          ),
        ),
      ],
    );
  }

  Widget _combinationsCard(EmployeeIdSettingsDetailModel details) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      icon: Icons.map_outlined,
      color: AppTheme.secondaryColor,
      title: 'Branch Combinations Preview',
      subtitle:
          '${details.combinationsPreview.length} '
          '${details.combinationsPreview.length == 1 ? 'location' : 'locations'}'
          ' sampled',
      rows: [
        for (final (index, combination)
            in details.combinationsPreview.indexed) ...[
          if (index > 0) const Divider(height: 1),
          Padding(
            key: ValueKey('employee-id-sample-${combination.locationId}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        combination.locationName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodyMedium?.color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (combination.locationPrefix.isNotEmpty)
                        Text(
                          'Prefix ${combination.locationPrefix}',
                          style: employeeIdTextStyle(
                            context,
                            base: theme.textTheme.labelLarge,
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 2,
                  children: [
                    SelectableText(
                      combination.previewId.isEmpty
                          ? '—'
                          : combination.previewId,
                      style: employeeIdTextStyle(
                        context,
                        base: theme.textTheme.bodySmall,
                      )?.copyWith(color: AppTheme.primaryColor),
                    ),
                    if (combination.nextNumber != null)
                      Text(
                        'Next #${combination.nextNumber}',
                        style: theme.textTheme.labelLarge,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _diagnosticsCard(EmployeeIdSettingsDetailsProvider provider) {
    final theme = Theme.of(context);
    final validating = provider.validationStatus == DataUiStatus.loading;
    final syncing = provider.syncStatus == DataUiStatus.loading;
    final validation = provider.validation;

    return InfoCardDetailed(
      icon: Icons.verified_outlined,
      color: AppTheme.primaryColor,
      title: 'Diagnostics & Synchronization',
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'Validate checks the rules against the company’s locations. '
            'Synchronizing re-reads the highest number each prefix has reached '
            'from the existing employees, so new IDs never collide.',
            style: theme.textTheme.labelLarge,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: employeeIdDenseButtonStyle(context),
                key: const ValueKey('employee-id-validate-button'),
                onPressed: validating || syncing
                    ? null
                    : () => provider.validateSettings(widget.settingsId),
                icon: validating
                    ? const EmployeeIdButtonSpinner()
                    : const Icon(Icons.verified_user_outlined),
                label: const Text('Validate Rules'),
              ),
              OutlinedButton.icon(
                style: employeeIdDenseButtonStyle(context),
                key: const ValueKey('employee-id-sync-button'),
                onPressed: validating || syncing
                    ? null
                    : () => provider.syncWithData(widget.settingsId),
                icon: syncing
                    ? const EmployeeIdButtonSpinner()
                    : const Icon(Icons.sync_rounded),
                label: const Text('Sync Sequence Counters'),
              ),
            ],
          ),
        ),
        if (validation != null) ..._validationRows(validation),
      ],
    );
  }

  List<Widget> _validationRows(EmployeeIdValidationResult validation) {
    final theme = Theme.of(context);
    return [
      Padding(
        key: const ValueKey('employee-id-validation'),
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Text(
          validation.rows.isEmpty
              ? 'Validated for ${validation.company}: the company has no '
                    'locations to check against.'
              : validation.invalidCount == 0
              ? 'Validated for ${validation.company}: every location checks '
                    'out.'
              : '${validation.invalidCount} of ${validation.rows.length} '
                    'locations failed for ${validation.company}.',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: validation.invalidCount == 0 ? Colors.green : Colors.red,
          ),
        ),
      ),
      for (final (index, row) in validation.rows.indexed) ...[
        if (index > 0) const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      row.locationName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.bodyMedium?.color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      row.valid && row.previewId.isNotEmpty
                          ? row.previewId
                          : row.message,
                      style: row.valid
                          ? employeeIdTextStyle(
                              context,
                              base: theme.textTheme.labelLarge,
                            )
                          : theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              GenericChip(
                label: row.valid ? 'Valid' : 'Invalid',
                color: row.valid ? Colors.green : Colors.red,
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _auditCard(EmployeeIdSettingsDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'System & Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created',
          value: formatCompanyGroupDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatCompanyGroupDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    EmployeeIdSettingsDetailsProvider provider,
    EmployeeIdSettingsDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Employee ID Settings',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Employee ID Settings',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// "Try it out": the tools panel in a card, with its own
/// [EmployeeIdToolsProvider] (created when the card is built, so a new key
/// starts it afresh).
class _SandboxCard extends StatelessWidget {
  final EmployeeIdSettingsDetailModel details;
  final bool canGenerate;

  const _SandboxCard({
    super.key,
    required this.details,
    required this.canGenerate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChangeNotifierProvider(
      create: (context) => EmployeeIdToolsProvider(
        repository: context.read<EmployeeIdSettingsRepository>(),
        settingId: details.id,
        companyId: details.companyId,
        startingNumber: details.startingNumber,
      )..loadOptions(),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 10,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: ShapeDecoration(
                      color: AppTheme.primaryColor.withAlpha(40),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Icon(
                      Icons.auto_fix_high_rounded,
                      size: 18,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Try It Out',
                          style: theme.textTheme.bodySmall?.apply(
                            color: theme.textTheme.bodyMedium?.color,
                            fontWeightDelta: 3,
                          ),
                        ),
                        Text(
                          'Preview or generate the next ID for any location.',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              EmployeeIdSandboxPanel(showGenerate: canGenerate),
            ],
          ),
        ),
      ),
    );
  }
}
