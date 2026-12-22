import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/utils/open_external.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/businessCompany/company_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/company_details_provider.dart';
import '../../providers/businessCompanyProviders/company_provider.dart';
import '../../repositories/businessCompanyRepositories/company_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/geo_data.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/company_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/company_utils.dart';
import '../../utils/decode_size.dart';

/// One company, from `{pk}/details/`: overview, contact and location,
/// profile, the five brand images, its sister companies and the audit
/// timestamps, with edit and audit history as the floating actions. (The API
/// has no delete.)
///
/// A thin shell around [_CompanyDetailsView] that creates the page's own
/// [CompanyDetailsProvider]: a sister company opens as another details page, and
/// each pushed page must keep its own record, so the provider lives with the
/// route rather than app-wide.
class CompanyDetailsScreen extends StatelessWidget {
  final int companyId;

  /// Defaults to [GeoData.instance]; tests pass their own.
  final GeoData? geo;

  const CompanyDetailsScreen({super.key, required this.companyId, this.geo});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CompanyDetailsProvider(
        repository: context.read<CompanyRepository>(),
        geo: geo,
      ),
      child: _CompanyDetailsView(companyId: companyId),
    );
  }
}

class _CompanyDetailsView extends StatefulWidget {
  final int companyId;

  const _CompanyDetailsView({required this.companyId});

  @override
  State<_CompanyDetailsView> createState() => _CompanyDetailsViewState();
}

class _CompanyDetailsViewState extends State<_CompanyDetailsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<CompanyDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.companyId),
      provider.loadCountries(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back. (Not
  /// when the list was never opened, e.g. this page was reached directly.)
  Future<void> _refreshList() {
    final list = context.read<CompanyProvider>();
    if (list.listStatus == DataUiStatus.initial) return Future.value();
    return list.refreshList();
  }

  Future<void> _openEdit(CompanyDetailModel details) async {
    final provider = context.read<CompanyDetailsProvider>();
    final result = await showAppSheet<CompanyFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => CompanyFormModal(initial: details, geo: provider.geo),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateCompany(widget.companyId, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  void _openHistory(
    CompanyDetailsProvider provider,
    CompanyDetailModel details,
  ) {
    // The sheet sits above this page's provider scope, so it is handed the
    // provider and listens to it directly.
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.companyId, force: true),
          title: 'Company History',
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

  Future<void> _launch(Uri uri) async {
    await openExternal(uri);
  }

  Future<void> _openWebsite(String url) async {
    final uri = Uri.tryParse(normalizeWebsite(url));
    if (uri == null) return;
    await _launch(uri);
  }

  void _openSister(CompanySister sister) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDetails,
      arguments: sister.id,
    );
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
    final provider = context.watch<CompanyDetailsProvider>();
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
                PermissionFeature.company,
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
              provider.fetchDetails(widget.companyId, force: true),
              provider.loadCountries(),
            ]);
          },
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Company Details',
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
    CompanyDetailsProvider provider,
    CompanyDetailModel? details,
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
      return [_message('No company details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(details),
            const SizedBox(height: 12),
            _contactCard(provider, details),
            const SizedBox(height: 12),
            _profileCard(details),
            const SizedBox(height: 12),
            _assetsCard(details),
            if (details.sisterCompanies.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sistersCard(details),
            ],
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  static String _orDash(String value) => value.trim().isEmpty ? '—' : value;

  Widget _overviewCard(CompanyDetailModel details) {
    final theme = Theme.of(context);
    final role = CompanyGroupRole.of(
      isParentCompany: details.isParentCompany,
      isSisterConcern: details.isSisterConcern,
    );

    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Company Overview',
      rows: [
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Company Name',
          value: details.name,
        ),
        InfoRow(
          icon: Icons.gavel_rounded,
          label: 'Legal Name',
          value: _orDash(details.legalName),
        ),
        InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Trading Name',
          value: _orDash(details.tradingName),
        ),
        InfoRow(
          icon: Icons.short_text_rounded,
          label: 'Short Name',
          value: _orDash(details.shortName),
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID Prefix',
          value: _orDash(details.employeeIdPrefix),
        ),
        InfoRow(
          icon: Icons.business_center_outlined,
          label: 'Company Type',
          value: _orDash(details.typeLabel),
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Company Group',
          value: _orDash(details.companyGroupName),
        ),
        InfoRow(
          icon: Icons.hub_outlined,
          label: 'Role in Group',
          valueWidget: _valueSlot(
            GenericChip(
              label: role.label,
              color: role.color,
              fontSize: theme.textTheme.labelLarge?.fontSize,
            ),
          ),
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: _valueSlot(
            CompanyStatusChip(
              status: details.status,
              label: details.statusLabel,
            ),
          ),
        ),
        InfoRow(
          icon: Icons.app_registration_rounded,
          label: 'Registration Number',
          value: _orDash(details.registrationNumber),
        ),
        InfoRow(
          icon: Icons.receipt_long_outlined,
          label: 'Tax ID / TIN / BIN',
          value: _orDash(details.taxId),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Founded Date',
          value: formatCompanyGroupDate(details.foundedDate),
        ),
        // The industries are chips in a wrap, right-aligned in the value slot.
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Associated Industries',
          value: details.industries.isEmpty ? '—' : null,
          valueWidget: details.industries.isEmpty
              ? null
              : _valueSlot(
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final industry in details.industries)
                        GenericChip(
                          label: industry.name,
                          color: AppTheme.primaryColor,
                          fontSize: theme.textTheme.labelLarge?.fontSize,
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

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

  Widget _contactCard(
    CompanyDetailsProvider provider,
    CompanyDetailModel details,
  ) {
    final countryName = details.country.isEmpty
        ? ''
        : provider.countryName(details.country);
    // The server's one-liner names the country; without it, build the line from
    // the parts (the country as a name, not the stored code).
    final fullAddress = details.fullAddress.trim().isNotEmpty
        ? details.fullAddress
        : [
            details.addressLine1,
            details.addressLine2,
            details.city,
            details.stateProvince,
            details.postalCode,
            countryName,
          ].where((part) => part.trim().isNotEmpty).join(', ');

    return InfoCardDetailed(
      icon: Icons.contact_mail_outlined,
      color: AppTheme.primaryColor,
      title: 'Contact & Location',
      rows: [
        InfoRow(
          icon: Icons.email_outlined,
          label: 'Email Address',
          value: details.email.isEmpty ? '—' : null,
          valueWidget: details.email.isEmpty
              ? null
              : _link(
                  key: const ValueKey('company-email'),
                  text: details.email,
                  onTap: () =>
                      _launch(Uri(scheme: 'mailto', path: details.email)),
                ),
        ),
        InfoRow(
          icon: Icons.phone_outlined,
          label: 'Phone Number',
          value: details.phone.isEmpty ? '—' : null,
          valueWidget: details.phone.isEmpty
              ? null
              : _link(
                  key: const ValueKey('company-phone'),
                  text: details.phone,
                  onTap: () => _launch(Uri(scheme: 'tel', path: details.phone)),
                ),
        ),
        InfoRow(
          icon: Icons.language_rounded,
          label: 'Official Website',
          value: details.website.isEmpty ? '—' : null,
          valueWidget: details.website.isEmpty
              ? null
              : _link(
                  key: const ValueKey('company-website'),
                  text: websiteLabel(details.website),
                  onTap: () => _openWebsite(details.website),
                ),
        ),
        InfoRow(
          icon: Icons.public_rounded,
          label: 'Country',
          value: _orDash(countryName),
        ),
        InfoRow(
          icon: Icons.location_city_rounded,
          label: 'City',
          value: _orDash(details.city),
        ),
        InfoRow(
          icon: Icons.map_outlined,
          label: 'State / Province',
          value: _orDash(details.stateProvince),
        ),
        InfoRow(
          icon: Icons.markunread_mailbox_outlined,
          label: 'Postal Code',
          value: _orDash(details.postalCode),
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Full Address',
          value: _orDash(fullAddress),
        ),
      ],
    );
  }

  Widget _textBlock(String label, String text, String emptyText) {
    final theme = Theme.of(context);
    final isEmpty = text.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            isEmpty ? emptyText : text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileCard(CompanyDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Corporate Profile & Statements',
      rows: [
        _textBlock('Tagline', details.tagLine, 'No tagline recorded'),
        _textBlock(
          'Company Description',
          details.description,
          'No description recorded',
        ),
        _textBlock(
          'Mission Statement',
          details.missionStatement,
          'No mission statement recorded',
        ),
        _textBlock(
          'Vision Statement',
          details.visionStatement,
          'No vision statement recorded',
        ),
      ],
    );
  }

  Widget _assetsCard(CompanyDetailModel details) {
    const assets = CompanyAsset.values;
    return InfoCardDetailed(
      icon: Icons.collections_outlined,
      color: AppTheme.primaryColor,
      title: 'Brand & Visual Assets',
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

  Widget _sistersCard(CompanyDetailModel details) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      icon: Icons.apartment_rounded,
      color: AppTheme.primaryColor,
      title: 'Sister Companies in Group',
      subtitle: details.companyGroupName.isEmpty
          ? null
          : details.companyGroupName,
      rows: [
        for (final sister in details.sisterCompanies)
          InkWell(
            key: ValueKey('company-sister-${sister.id}'),
            onTap: () => _openSister(sister),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  Icon(
                    Icons.business_rounded,
                    size: theme.textTheme.bodyMedium?.fontSize,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                  Expanded(
                    child: Text(
                      sister.name,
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

  Widget _auditCard(CompanyDetailModel details) {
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
    CompanyDetailsProvider provider,
    CompanyDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(provider, details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Company',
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
  final CompanyAsset asset;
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
          key: ValueKey('company-asset-view-${asset.field}'),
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
