import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/utils/open_external.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/businessCompany/company_location_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/businessCompanyProviders/company_location_details_provider.dart';
import '../../providers/businessCompanyProviders/company_location_provider.dart';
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
import 'modals/company_location_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/company_location_utils.dart';

/// One company location, from `{pk}/details/`: overview, address and contact,
/// and the audit timestamps, with edit, delete and audit history as the
/// floating actions (each gated on its own permission).
class CompanyLocationDetailsScreen extends StatefulWidget {
  final int locationId;

  const CompanyLocationDetailsScreen({super.key, required this.locationId});

  @override
  State<CompanyLocationDetailsScreen> createState() =>
      _CompanyLocationDetailsScreenState();
}

class _CompanyLocationDetailsScreenState
    extends State<CompanyLocationDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<CompanyLocationDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.locationId),
      provider.loadCountries(),
      // Only an edit needs the company and type options.
      if (provider.hasUpdatePermission) provider.fetchOptions(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back. (Not
  /// when the list was never opened, e.g. this page was reached directly: it
  /// has no company to ask for.)
  Future<void> _refreshList() {
    final list = context.read<CompanyLocationProvider>();
    if (list.listStatus == DataUiStatus.initial) return Future.value();
    return list.refreshList();
  }

  Future<void> _openEdit(CompanyLocationDetailModel details) async {
    final provider = context.read<CompanyLocationDetailsProvider>();
    final result = await showAppSheet<CompanyLocationFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => CompanyLocationFormModal(
        initial: details,
        companies: provider.companies,
        locationTypes: provider.locationTypes,
        geo: provider.geo,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateLocation(widget.locationId, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(CompanyLocationDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Location',
        subtitle:
            'Are you sure you want to delete this company location? '
            'Records that depend on it may be removed with it.',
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
              .read<CompanyLocationDetailsProvider>()
              .deleteLocation(widget.locationId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(CompanyLocationDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<CompanyLocationDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.locationId, force: true),
          title: 'Company Location History',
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyLocationDetailsProvider>();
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
                PermissionFeature.companyLocation,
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
              provider.fetchDetails(widget.locationId, force: true),
              provider.loadCountries(),
            ]);
          },
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Company Location Details',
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
    CompanyLocationDetailsProvider provider,
    CompanyLocationDetailModel? details,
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
      return [_message('No company location details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(details),
            const SizedBox(height: 12),
            _addressCard(provider, details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  static String _orDash(String value) => value.trim().isEmpty ? '—' : value;

  Widget _overviewCard(CompanyLocationDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Location Overview',
      rows: [
        InfoRow(
          icon: Icons.location_on_outlined,
          label: 'Location Name',
          value: details.name,
        ),
        InfoRow(
          icon: Icons.qr_code_2_rounded,
          label: 'Location Code',
          value: details.locationCode.isEmpty ? '—' : null,
          valueWidget: details.locationCode.isEmpty
              ? null
              : _valueSlot(CompanyLocationCodeChip(code: details.locationCode)),
        ),
        InfoRow(
          icon: Icons.short_text_rounded,
          label: 'Short Name',
          value: _orDash(details.shortName),
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Location Type',
          valueWidget: details.typeLabel.isEmpty
              ? null
              : _valueSlot(CompanyLocationTypeChip(label: details.typeLabel)),
          value: details.typeLabel.isEmpty ? '—' : null,
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Location ID Prefix',
          value: _orDash(details.locationIdPrefix),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Affiliated Company',
          value: _orDash(details.companyName),
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: _valueSlot(
            CompanyLocationStatusChip(isActive: details.isActive),
          ),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Opening Date',
          value: formatCompanyGroupDate(details.openingDate),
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

  Widget _addressCard(
    CompanyLocationDetailsProvider provider,
    CompanyLocationDetailModel details,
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
      title: 'Address & Contact Information',
      rows: [
        InfoRow(
          icon: Icons.email_outlined,
          label: 'Email Address',
          value: details.email.isEmpty ? '—' : null,
          valueWidget: details.email.isEmpty
              ? null
              : _link(
                  key: const ValueKey('location-email'),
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
                  key: const ValueKey('location-phone'),
                  text: details.phone,
                  onTap: () => _launch(Uri(scheme: 'tel', path: details.phone)),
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
          icon: Icons.home_outlined,
          label: 'Address Line 1',
          value: _orDash(details.addressLine1),
        ),
        if (details.addressLine2.trim().isNotEmpty)
          InfoRow(
            icon: Icons.home_work_outlined,
            label: 'Address Line 2',
            value: details.addressLine2,
          ),
        InfoRow(
          icon: Icons.pin_drop_outlined,
          label: 'Full Address',
          value: _orDash(fullAddress),
        ),
      ],
    );
  }

  Widget _auditCard(CompanyLocationDetailModel details) {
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
    CompanyLocationDetailsProvider provider,
    CompanyLocationDetailModel? details,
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
          tooltip: 'Edit Company Location',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Company Location',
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
