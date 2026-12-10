import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_details_provider.dart';
import '../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../permissions/shared/permission_details_scaffold.dart';
import 'modals/asset_form_modals.dart';
import 'utils/asset_setup_widgets.dart';

/// One asset: what it is and who has it, then its past assignments, custodians
/// and statuses.
class AssetDetailsScreen extends StatelessWidget {
  final String id;

  const AssetDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetDetailsProvider(
      repository: context.read<AssetRepository>(),
      id: id,
    ),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage>
    with SingleTickerProviderStateMixin {
  late final AssetDetailsProvider _provider = context
      .read<AssetDetailsProvider>();

  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  void _edit(AssetRecord record) => showAssetSheet<void>(
    context,
    AssetFormModal(
      repository: _provider.repository,
      companyId: record.companyId,
      record: record,
      onSave: _provider.update,
    ),
  );

  void _changeStatus() => showAssetSheet<void>(
    context,
    AssetStatusModal(
      choices: {
        for (final status in _provider.statusMoves)
          status: assetChoiceLabel(_provider.choices.statuses, status),
      },
      onSave: _provider.changeStatus,
    ),
  );

  Future<void> _delete(AssetRecord record) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Asset',
      subtitle: 'Delete ${record.name} (${record.code})?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete() && mounted) _back();
  }

  void _history(AssetRecord record) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetHistoryById(record.id),
    title: 'Asset History',
    name: record.name,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget get _backButton => IconButton(
    tooltip: 'Back',
    onPressed: _back,
    icon: const Icon(Icons.arrow_back_ios_new_rounded),
  );

  /// The page before there is a record to put in tabs.
  Widget _plain(Widget body) => Scaffold(
    appBar: AppBar(leading: _backButton, title: const Text('Asset Details')),
    body: SafeArea(child: body),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetDetailsProvider>();
    final record = provider.record;
    const skeleton = GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    final checking =
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading;

    // A refresh re-checks permissions; keep a shown record on screen.
    if (checking && record == null) return _plain(skeleton);
    if (!checking && !provider.canView) {
      return _plain(
        Center(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              AssetDetailsProvider.feature,
              PermissionAction.view,
            ),
          ),
        ),
      );
    }
    if (record == null) {
      if (provider.status != DataUiStatus.error) return _plain(skeleton);
      return _plain(
        Center(
          child: AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.error!,
            onRetry: provider.load,
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: PermissionTabsView(
          leading: _backButton,
          title: record.name,
          subtitle: record.code,
          actions: const [],
          controller: _tabs,
          tabs: const [
            TabHeader(title: 'Overview', icon: Icons.dashboard_outlined),
            TabHeader(
              title: 'Assignments',
              icon: Icons.assignment_ind_outlined,
            ),
            TabHeader(title: 'Custodians', icon: Icons.groups_2_outlined),
            TabHeader(title: 'Status History', icon: Icons.timeline_rounded),
          ],
          children: [
            _tab('overview', _overview(record), fab: _fab(provider, record)),
            _tab('assignments', _assignments(record)),
            _tab('custodians', _custodians(record)),
            _tab('statuses', _statuses(record)),
          ],
        ),
      ),
    );
  }

  Widget _tab(String key, Widget sliver, {Widget? fab}) => AssetDetailTab(
    storageKey: key,
    onRefresh: _refresh,
    sliver: sliver,
    fab: fab,
  );

  Widget? _fab(AssetDetailsProvider provider, AssetRecord record) => assetFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.statusMoves.isNotEmpty)
      ActionButton(
        icon: Icons.published_with_changes_rounded,
        color: Colors.orange,
        tooltip: 'Change Status',
        onPressed: _changeStatus,
      ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Asset',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Asset',
        onPressed: () => _delete(record),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  static const _margin = EdgeInsets.fromLTRB(16, 0, 16, 12);

  static String _orDash(String? value) =>
      value == null || value.isEmpty ? '—' : value;

  static IconData _fieldIcon(String key) => switch (assetFieldInput(key)) {
    AssetFieldInput.date => Icons.event_outlined,
    AssetFieldInput.decimal || AssetFieldInput.integer => Icons.numbers_rounded,
    AssetFieldInput.toggle => Icons.check_circle_outline_rounded,
    _ => Icons.label_outline_rounded,
  };

  /// A configurable field's value as it is read.
  static String _fieldValue(AssetRecord record, String key) {
    switch (assetFieldInput(key)) {
      case AssetFieldInput.toggle:
        return record.flag(key) ? 'Yes' : 'No';
      case AssetFieldInput.date:
        return assetDate(record.text(key));
      case AssetFieldInput.landUnit:
        return _orDash(record.landUnitLabel ?? record.text(key));
      case AssetFieldInput.decimal:
        final number = double.tryParse(record.text(key));
        return number == null ? '—' : assetMoney(number);
      case AssetFieldInput.integer ||
          AssetFieldInput.text ||
          AssetFieldInput.longText:
        return _orDash(record.text(key));
    }
  }

  List<Widget> _fieldRows(AssetRecord record, Iterable<String> keys) => [
    for (final key in keys)
      InfoRow(
        icon: _fieldIcon(key),
        label: assetFieldLabels[key]!,
        value: _fieldValue(record, key),
      ),
  ];

  Widget _overview(AssetRecord record) {
    final asked = assetFieldsAsked(record.schema);
    final specifications = asked.where((k) => !assetFieldIsPurchase(k));
    final purchase = asked.where(assetFieldIsPurchase);
    final depreciation = record.depreciation;
    String percent(double? value) =>
        value == null ? '—' : '${assetMoney(value)}%';

    return assetCardsSliver([
      InfoCardDetailed(
        margin: _margin,
        icon: Icons.inventory_2_outlined,
        color: AppTheme.secondaryColor,
        title: 'Asset Overview',
        rows: [
          InfoRow(
            icon: Icons.qr_code_2_rounded,
            label: 'Asset Code',
            value: record.code,
          ),
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: GenericChip(
                  label: record.statusLabel,
                  color: assetStatusColor(record.status),
                ),
              ),
            ),
          ),
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Category',
            value: _orDash(record.categoryName),
          ),
          InfoRow(
            icon: Icons.account_tree_outlined,
            label: 'Sub Category',
            value: _orDash(record.subCategoryName),
          ),
          InfoRow(
            icon: Icons.business_rounded,
            label: 'Company',
            value: _orDash(record.companyName),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: _margin,
        icon: Icons.person_pin_circle_outlined,
        color: Colors.teal,
        title: 'Where It Is',
        rows: [
          InfoRow(
            icon: Icons.location_on_outlined,
            label: 'Location',
            value: _orDash(record.location),
          ),
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Custodian',
            value: _orDash(record.custodian),
          ),
          InfoRow(
            icon: Icons.work_outline_rounded,
            label: 'Project',
            value: _orDash(record.project),
          ),
        ],
      ),
      if (specifications.isNotEmpty)
        InfoCardDetailed(
          margin: _margin,
          icon: Icons.tune_rounded,
          color: Colors.indigo,
          title: 'Specifications',
          rows: _fieldRows(record, specifications),
        ),
      if (purchase.isNotEmpty)
        InfoCardDetailed(
          margin: _margin,
          icon: Icons.receipt_long_outlined,
          color: Colors.orange,
          title: 'Purchase & Insurance',
          rows: _fieldRows(record, purchase),
        ),
      if (depreciation.isDepreciable)
        InfoCardDetailed(
          margin: _margin,
          icon: Icons.trending_down_rounded,
          color: Colors.blueGrey,
          title: 'Depreciation',
          rows: [
            InfoRow(
              icon: Icons.functions_rounded,
              label: 'Method',
              value: _orDash(depreciation.method),
            ),
            InfoRow(
              icon: Icons.schedule_rounded,
              label: 'Useful Life',
              value: depreciation.usefulLifeMonths == null
                  ? '—'
                  : assetCount(depreciation.usefulLifeMonths!, 'month'),
            ),
            InfoRow(
              icon: Icons.savings_outlined,
              label: 'Residual Value',
              value: percent(depreciation.residualPercent),
            ),
            if (depreciation.rate != null)
              InfoRow(
                icon: Icons.percent_rounded,
                label: 'Annual Rate',
                value: percent(depreciation.rate),
              ),
            InfoRow(
              icon: Icons.event_outlined,
              label: 'Convention',
              value: assetChoiceLabel(const {}, depreciation.convention),
            ),
          ],
        ),
    ]);
  }

  // ── History tabs ──────────────────────────────────────────────────────────

  Widget _empty(IconData icon, String text) =>
      assetCentredSliver(AssetMessage(icon: icon, text: text));

  /// "1 Jan 2026 – 3 Mar 2026", or "Since 1 Jan 2026" while it still holds.
  static String _period(String? from, String? to) => to == null
      ? 'Since ${assetDate(from)}'
      : '${assetDate(from)} – ${assetDate(to)}';

  Widget _assignments(AssetRecord record) {
    if (record.assignments.isEmpty) {
      return _empty(
        Icons.assignment_ind_outlined,
        'This asset has never been assigned.',
      );
    }
    return assetCardsSliver([
      for (final entry in record.assignments)
        AssetCard(
          title: entry.operator ?? entry.location ?? 'Assignment',
          subtitle: _period(entry.from, entry.to),
          chips: [
            if (entry.status != null)
              GenericChip(label: entry.status!, color: Colors.indigo),
          ],
          lines: [
            if (entry.operator != null && entry.location != null)
              (Icons.location_on_outlined, entry.location!),
            if (entry.project != null)
              (Icons.work_outline_rounded, entry.project!),
            if (entry.condition != null)
              (Icons.health_and_safety_outlined, entry.condition!),
            if (entry.notes != null) (Icons.notes_rounded, entry.notes!),
          ],
        ),
    ]);
  }

  Widget _custodians(AssetRecord record) {
    if (record.custodians.isEmpty) {
      return _empty(
        Icons.groups_2_outlined,
        'No custodian has been recorded for this asset.',
      );
    }
    return assetCardsSliver([
      for (final entry in record.custodians)
        AssetCard(
          title: entry.name,
          subtitle: _period(entry.from, entry.to),
          lines: [
            if (entry.designation != null)
              (Icons.badge_outlined, entry.designation!),
          ],
        ),
    ]);
  }

  Widget _statuses(AssetRecord record) {
    if (record.statuses.isEmpty) {
      return _empty(Icons.timeline_rounded, 'No status changes are recorded.');
    }
    return assetCardsSliver([
      for (final entry in record.statuses)
        AssetCard(
          title: assetChoiceLabel(_provider.choices.statuses, entry.status),
          subtitle: entry.at,
        ),
    ]);
  }
}
