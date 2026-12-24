import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/offboarding/offboarding_policy_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/offboarding_policy_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/offboarding_policy_form_modal.dart';
import 'utils/offboarding_policy_widgets.dart';
import 'utils/offboarding_widgets.dart';

/// Details page for one notice-period policy, shared by Resignation Policy and
/// Termination Policy: the policy, how many records use it, and its notes. Edit,
/// delete and the per-record audit history are FAB actions, each gated on its
/// permission. Deleting leaves the page; the backend refuses while resignations /
/// terminations use the policy, and its message is toasted.
///
/// Each feature supplies its own [provider] and [refreshList] (the list
/// provider's `refreshAfterChange`, which has to be handed in because the two
/// providers share no state). The host rebuilds this when its provider notifies
/// (it watches the provider).
class OffboardingPolicyDetailsScreen extends StatefulWidget {
  final OffboardingPolicyDetailsProviderBase provider;
  final int policyId;

  /// "Resignation Policy" / "Termination Policy".
  final String title;

  /// "Resignation" / "Termination" — what the policy is used by.
  final String recordName;
  final Future<void> Function() refreshList;

  const OffboardingPolicyDetailsScreen({
    super.key,
    required this.provider,
    required this.policyId,
    required this.title,
    required this.recordName,
    required this.refreshList,
  });

  @override
  State<OffboardingPolicyDetailsScreen> createState() =>
      _OffboardingPolicyDetailsScreenState();
}

class _OffboardingPolicyDetailsScreenState
    extends State<OffboardingPolicyDetailsScreen> {
  OffboardingPolicyDetailsProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.fetchDetails(widget.policyId, force: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  Future<void> _openEditModal(OffboardingPolicyModel policy) async {
    final result = await showAppSheet<OffboardingPolicyFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => OffboardingPolicyFormModal(
        policyTitle: widget.title,
        initial: policy,
      ),
    );
    if (result == null || !mounted) return;
    final success = await _provider.updatePolicy(
      widget.policyId,
      name: result.name,
      days: result.days,
      description: result.description,
    );
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmDelete(OffboardingPolicyModel policy) async {
    final deleted = await confirmOffboardingDelete(
      context,
      title: 'Delete ${widget.title}',
      message: 'Are you sure you want to delete this notice period policy?',
      content: Text(
        '${policy.name} — ${policy.daysLabel}',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      onDelete: () => _provider.deletePolicy(widget.policyId),
    );
    if (!deleted || !mounted) return;
    await widget.refreshList();
    if (mounted) _goBack();
  }

  void _openHistory(OffboardingPolicyModel? policy) {
    final provider = _provider;
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.policyId, force: true),
          title: '${widget.title} History',
          moduleHeaderWidget: Text(
            provider.details?.name ?? policy?.name ?? widget.title,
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

  @override
  Widget build(BuildContext context) {
    final provider = _provider;

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: _backBar(),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: _backBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                provider.permissionFeature,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title: details == null || details.name.isEmpty
                ? '${widget.title} Details'
                : details.name,
            subtitle: details?.companyName,
          ),
        ],
        body: SafeArea(
          top: false,
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            floatingActionButton: _buildFab(details),
            body: RefreshIndicator(
              onRefresh: () =>
                  provider.fetchDetails(widget.policyId, force: true),
              child: CustomScrollView(
                slivers: [
                  if (provider.detailsStatus == DataUiStatus.initial ||
                      provider.detailsStatus == DataUiStatus.loading)
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 2,
                        itemHeight: 170,
                      ),
                    )
                  else if (provider.detailsStatus == DataUiStatus.error)
                    OffboardingMessageSliver(
                      message:
                          provider.detailsError ??
                          'Failed to load ${widget.title} details',
                    )
                  else if (details == null)
                    const OffboardingMessageSliver(
                      message: 'No details available',
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      sliver: SliverList.list(
                        children: [
                          _policyCard(context, details),
                          const SizedBox(height: 12),
                          offboardingTextCard(
                            context,
                            icon: Icons.notes_rounded,
                            color: AppStatusColors.hue(AccentHue.teal),
                            title: 'Description',
                            text: details.description,
                            emptyText: 'No description provided.',
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _policyCard(BuildContext context, OffboardingPolicyModel policy) {
    return InfoCardDetailed(
      icon: Icons.policy_outlined,
      color: AppTheme.primaryColor,
      title: 'Policy Specifications',
      subtitle: policy.name.isEmpty ? null : policy.name,
      rows: [
        InfoRow(
          icon: Icons.label_outline_rounded,
          label: 'Notice Period Name',
          value: offboardingOrDash(policy.name),
        ),
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Notice Period',
          value: policy.daysLabel,
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: offboardingOrDash(policy.companyName),
        ),
        InfoRow(
          icon: Icons.link_rounded,
          label: 'Used By',
          value: offboardingPolicyUsage(policy.linkedCount, widget.recordName),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Created At',
          value: formatOffboardingDateTime(policy.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatOffboardingDateTime(policy.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(OffboardingPolicyModel? details) {
    final provider = _provider;
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete ${widget.title}',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEditModal(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit ${widget.title}',
        ),
    ];

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: actions.first.color,
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: _goBack,
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
      ),
    );
  }
}
