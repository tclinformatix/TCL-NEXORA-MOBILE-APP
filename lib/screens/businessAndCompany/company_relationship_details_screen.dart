import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/businessCompany/company_relationship_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/company_relationship_details_provider.dart';
import '../../providers/businessCompanyProviders/company_relationship_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/company_relationship_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/company_relationship_hierarchy_widgets.dart';
import 'utils/company_relationship_utils.dart';

/// One company relationship, from `{pk}/details/`: the two companies and what
/// joins them, its specifications, the corporate network around each company
/// and the audit timestamps, with edit, delete and audit history as the
/// floating actions (each gated on its own permission). The two companies open
/// their own pages for a user who may view companies.
class CompanyRelationshipDetailsScreen extends StatefulWidget {
  final int relationshipId;

  const CompanyRelationshipDetailsScreen({
    super.key,
    required this.relationshipId,
  });

  @override
  State<CompanyRelationshipDetailsScreen> createState() =>
      _CompanyRelationshipDetailsScreenState();
}

class _CompanyRelationshipDetailsScreenState
    extends State<CompanyRelationshipDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<CompanyRelationshipDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.relationshipId),
      // Only an edit needs the type options.
      if (provider.hasUpdatePermission) provider.fetchOptions(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back. (Not
  /// when the list was never opened, e.g. this page was reached directly: it
  /// has no company to ask for.)
  Future<void> _refreshList() {
    final list = context.read<CompanyRelationshipProvider>();
    if (list.listStatus == DataUiStatus.initial &&
        list.hierarchyStatus == DataUiStatus.initial) {
      return Future.value();
    }
    return list.refreshList();
  }

  Future<void> _openEdit(CompanyRelationshipDetailModel details) async {
    final provider = context.read<CompanyRelationshipDetailsProvider>();
    final result = await showAppSheet<CompanyRelationshipFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => CompanyRelationshipFormModal(
        initial: details,
        companies: provider.companies,
        relationshipTypes: provider.relationshipTypes,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateRelationship(
      widget.relationshipId,
      result,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(CompanyRelationshipDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Relationship',
        subtitle:
            'Are you sure you want to delete this company relationship? '
            'Only the link between the two companies is removed; neither '
            'company is affected.',
        content: Text(
          details.title,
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
              .read<CompanyRelationshipDetailsProvider>()
              .deleteRelationship(widget.relationshipId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(CompanyRelationshipDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<CompanyRelationshipDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.relationshipId, force: true),
          title: 'Company Relationship History',
          moduleHeaderWidget: Text(
            details.title,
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

  void _openCompany(int companyId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDetails,
      arguments: companyId,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyRelationshipDetailsProvider>();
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
                PermissionFeature.companyRelationship,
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
              provider.fetchDetails(widget.relationshipId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Company Relationship Details',
                subtitle: details?.title,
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
    CompanyRelationshipDetailsProvider provider,
    CompanyRelationshipDetailModel? details,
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
      return [_message('No company relationship details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _flowCard(provider, details),
            const SizedBox(height: 12),
            _specsCard(provider, details),
            const SizedBox(height: 12),
            _networkCard(provider, details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  static String _orDash(String value) => value.trim().isEmpty ? '—' : value;

  /// `InfoRow` puts its `valueWidget` straight into a `Row`, so a wide chip or
  /// link would squeeze the label to nothing; this gives it a flexible,
  /// right-aligned slot that wraps instead.
  Widget _valueSlot(Widget child) => Expanded(
    child: Align(alignment: Alignment.centerRight, child: child),
  );

  Widget _link({
    required Key key,
    required String text,
    required VoidCallback onTap,
  }) {
    return _valueSlot(
      InkWell(
        key: key,
        onTap: onTap,
        child: Text(
          text,
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: AppTheme.primaryColor,
            fontWeight: FontWeight.bold,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  Widget _flowCard(
    CompanyRelationshipDetailsProvider provider,
    CompanyRelationshipDetailModel details,
  ) {
    final canOpen = provider.hasCompanyViewPermission;
    return InfoCardDetailed(
      icon: Icons.link_rounded,
      color: companyRelationshipTypeStyle(details.relationshipType).color,
      title: 'Inter-Company Relationship Mapping',
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: CompanyRelationshipFlow(
            fromName: details.fromCompanyName,
            toName: details.toCompanyName,
            fromShortName: details.fromCompanyShortName,
            toShortName: details.toCompanyShortName,
            type: details.relationshipType,
            typeLabel: details.typeLabel,
            ownershipPercentage: details.ownershipPercentage,
            effective: details.startDate == null
                ? null
                : 'Effective: ${formatCompanyGroupDate(details.startDate)}',
            onFromTap: canOpen
                ? () => _openCompany(details.fromCompanyId)
                : null,
            onToTap: canOpen ? () => _openCompany(details.toCompanyId) : null,
          ),
        ),
      ],
    );
  }

  Widget _specsCard(
    CompanyRelationshipDetailsProvider provider,
    CompanyRelationshipDetailModel details,
  ) {
    final canOpen = provider.hasCompanyViewPermission;
    final stake = details.ownershipPercentage;

    InfoRow companyRow({
      required IconData icon,
      required String label,
      required Key key,
      required String name,
      required int id,
    }) {
      return InfoRow(
        icon: icon,
        label: label,
        value: _orDash(name),
        valueWidget: canOpen && name.isNotEmpty
            ? _link(key: key, text: name, onTap: () => _openCompany(id))
            : null,
      );
    }

    return InfoCardDetailed(
      icon: Icons.fact_check_outlined,
      color: AppTheme.secondaryColor,
      title: 'Relationship Specifications',
      rows: [
        companyRow(
          icon: Icons.domain_rounded,
          label: 'Source Company',
          key: const ValueKey('relationship-from-company'),
          name: details.fromCompanyName,
          id: details.fromCompanyId,
        ),
        companyRow(
          icon: Icons.apartment_rounded,
          label: 'Target Company',
          key: const ValueKey('relationship-to-company'),
          name: details.toCompanyName,
          id: details.toCompanyId,
        ),
        InfoRow(
          icon: companyRelationshipTypeStyle(details.relationshipType).icon,
          label: 'Relationship Type',
          valueWidget: _valueSlot(
            CompanyRelationshipTypeChip(
              type: details.relationshipType,
              label: details.typeLabel,
            ),
          ),
        ),
        InfoRow(
          icon: Icons.pie_chart_outline_rounded,
          label: 'Ownership Percentage',
          value: stake == null ? '—' : null,
          valueWidget: stake == null
              ? null
              : _valueSlot(
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        formatOwnershipPercentage(stake),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (stake > 50)
                        GenericChip(
                          label: 'Majority Ownership',
                          color: Colors.green,
                          fontSize: Theme.of(
                            context,
                          ).textTheme.labelLarge?.fontSize,
                        ),
                    ],
                  ),
                ),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Start Date',
          value: formatCompanyGroupDate(details.startDate),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'End Date',
          value: details.endDate == null
              ? 'Ongoing (no expiry)'
              : formatCompanyGroupDate(details.endDate),
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Validity Status',
          valueWidget: _valueSlot(
            CompanyRelationshipStatusChip(isActive: details.isActive),
          ),
        ),
        InfoRow(
          icon: Icons.notes_rounded,
          label: 'Notes / Terms',
          value: details.description.trim().isEmpty
              ? 'No additional notes provided.'
              : details.description,
        ),
      ],
    );
  }

  Widget _networkCard(
    CompanyRelationshipDetailsProvider provider,
    CompanyRelationshipDetailModel details,
  ) {
    final loading = provider.networkStatus == DataUiStatus.loading;
    return InfoCardDetailed(
      icon: Icons.account_tree_outlined,
      color: AppTheme.primaryColor,
      title: 'Corporate Hierarchy & Related Network',
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            spacing: 10,
            children: [
              CompanyNetworkPanel(
                companyName: details.fromCompanyName,
                hierarchy: provider.fromHierarchy,
                loading: loading,
              ),
              CompanyNetworkPanel(
                companyName: details.toCompanyName,
                hierarchy: provider.toHierarchy,
                loading: loading,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _auditCard(CompanyRelationshipDetailModel details) {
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
    CompanyRelationshipDetailsProvider provider,
    CompanyRelationshipDetailModel? details,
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
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Company Relationship',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Company Relationship',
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
