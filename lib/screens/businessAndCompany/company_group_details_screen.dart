import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/utils/open_external.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/businessCompany/company_group_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/company_group_details_provider.dart';
import '../../providers/businessCompanyProviders/company_group_provider.dart';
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
import 'modals/company_group_modals.dart';
import 'utils/company_group_utils.dart';
import '../../utils/decode_size.dart';

/// One company group, from `{pk}/detail/`: overview, description, the four
/// brand images, the companies in the group, and edit / delete / audit history
/// as the floating actions.
class CompanyGroupDetailsScreen extends StatefulWidget {
  final int companyGroupId;

  const CompanyGroupDetailsScreen({super.key, required this.companyGroupId});

  @override
  State<CompanyGroupDetailsScreen> createState() =>
      _CompanyGroupDetailsScreenState();
}

class _CompanyGroupDetailsScreenState extends State<CompanyGroupDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<CompanyGroupDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.companyGroupId),
      provider.loadCountries(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<CompanyGroupProvider>().refreshList();
  }

  Future<void> _openEdit(CompanyGroupDetailModel details) async {
    final provider = context.read<CompanyGroupDetailsProvider>();
    final result = await showAppSheet<CompanyGroupFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          CompanyGroupFormModal(initial: details, geo: provider.geo),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateCompanyGroup(
      widget.companyGroupId,
      result,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(CompanyGroupDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Group',
        subtitle: 'Are you sure you want to delete this company group?',
        content: Text(
          details.name,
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
              .read<CompanyGroupDetailsProvider>()
              .deleteCompanyGroup(widget.companyGroupId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(CompanyGroupDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<CompanyGroupDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.companyGroupId, force: true),
          title: 'Company Group History',
          moduleHeaderWidget: Text(
            details.name,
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

  /// Opens the company's own details page (which checks the Company
  /// permission itself).
  void _openCompany(CompanyGroupCompany company) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDetails,
      arguments: company.id,
    );
  }

  Future<void> _openWebsite(String url) async {
    final uri = Uri.tryParse(normalizeWebsite(url));
    if (uri == null) return;
    await openExternal(uri);
  }

  void _previewImage(String title, String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(title),
              trailing: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.contain,
                    placeholder: (_, _) => const Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                    errorWidget: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(32),
                      child: Icon(Icons.broken_image_outlined, size: 48),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyGroupDetailsProvider>();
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
                PermissionFeature.companyGroup,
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
          onRefresh: () async {
            await Future.wait([
              provider.fetchDetails(widget.companyGroupId, force: true),
              provider.loadCountries(),
            ]);
          },
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Company Group Details',
                subtitle: details?.name,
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
    CompanyGroupDetailsProvider provider,
    CompanyGroupDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) {
      return [_message('No company group details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(provider, details),
            const SizedBox(height: 12),
            _descriptionCard(details),
            const SizedBox(height: 12),
            _assetsCard(details),
            const SizedBox(height: 12),
            _companiesCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _overviewCard(
    CompanyGroupDetailsProvider provider,
    CompanyGroupDetailModel details,
  ) {
    final theme = Theme.of(context);
    final headquarters = formatHeadquarters(
      city: details.headquartersCity,
      countryName: provider.countryName(details.headquartersCountry),
    );

    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Company Group Overview',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Group Name',
          value: details.name,
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Headquarters',
          value: headquarters ?? '—',
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Founded Date',
          value: formatCompanyGroupDate(details.foundedDate),
        ),
        InfoRow(
          icon: Icons.language_rounded,
          label: 'Website',
          value: details.website.isEmpty ? '—' : null,
          valueWidget: details.website.isEmpty
              ? null
              : InkWell(
                  key: const ValueKey('company-group-website'),
                  onTap: () => _openWebsite(details.website),
                  child: Text(
                    websiteLabel(details.website),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Companies',
          value: details.companyCount.toString(),
        ),
      ],
    );
  }

  Widget _descriptionCard(CompanyGroupDetailModel details) {
    final theme = Theme.of(context);
    final isEmpty = details.description.isEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Description',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isEmpty ? 'No description provided.' : details.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _assetsCard(CompanyGroupDetailModel details) {
    const assets = CompanyGroupAsset.values;
    return InfoCardDetailed(
      icon: Icons.collections_outlined,
      color: AppTheme.primaryColor,
      title: 'Brand & Logo Assets',
      rows: [
        for (var i = 0; i < assets.length; i += 2) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                for (final asset in assets.skip(i).take(2))
                  Expanded(
                    child: _AssetPreviewTile(
                      asset: asset,
                      url: details.assetUrl(asset),
                      onView: (url) => _previewImage(asset.title, url),
                    ),
                  ),
                if (assets.skip(i).take(2).length == 1)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _companiesCard(CompanyGroupDetailModel details) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      icon: Icons.business_rounded,
      color: AppTheme.primaryColor,
      title: 'Affiliated Companies',
      rows: [
        if (details.companies.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No affiliated companies associated with this company group.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.labelLarge?.color,
              ),
            ),
          )
        else
          for (final company in details.companies)
            InkWell(
              key: ValueKey('company-group-company-${company.id}'),
              onTap: () => _openCompany(company),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.apartment_rounded,
                      size: theme.textTheme.bodyMedium?.fontSize,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                    Expanded(
                      child: Text(
                        company.name,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _auditCard(CompanyGroupDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'Audit Information',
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
    CompanyGroupDetailsProvider provider,
    CompanyGroupDetailModel? details,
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
          tooltip: 'Delete Company Group',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Company Group',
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

/// One brand image: a preview that opens full size on tap, or a "Not set"
/// placeholder.
class _AssetPreviewTile extends StatelessWidget {
  final CompanyGroupAsset asset;
  final String? url;
  final void Function(String url) onView;

  const _AssetPreviewTile({
    required this.asset,
    required this.url,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final address = url;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          asset.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          asset.dimensions,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        InkWell(
          key: ValueKey('company-group-asset-view-${asset.field}'),
          onTap: address == null ? null : () => onView(address),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 96,
            padding: const EdgeInsets.all(8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
            ),
            child: address == null
                ? Icon(
                    Icons.image_not_supported_outlined,
                    size: 28,
                    color: theme.textTheme.labelLarge?.color,
                  )
                : CachedNetworkImage(
                    imageUrl: address,
                    memCacheHeight: DecodeSize.of(context, 80),
                    fit: BoxFit.contain,
                    placeholder: (_, _) => const SizedBox.shrink(),
                    errorWidget: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.center,
          child: address == null
              ? GenericChip(
                  label: 'Not set',
                  color: Colors.grey,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                )
              : GenericChip(
                  label: 'Uploaded',
                  color: Colors.green,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
        ),
      ],
    );
  }
}
