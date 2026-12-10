import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_class_details_provider.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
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
import 'asset_class_list_view.dart';
import 'asset_screen.dart';
import 'modals/asset_form_modals.dart';
import 'modals/asset_setup_modals.dart';
import 'utils/asset_setup_widgets.dart';

/// One category or sub category: what it is, the fields it asks an asset for,
/// and what is filed under it.
class AssetClassDetailsScreen extends StatelessWidget {
  final AssetClassKind kind;
  final String id;
  final String companyId;

  const AssetClassDetailsScreen({
    super.key,
    required this.kind,
    required this.id,
    required this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetClassDetailsProvider(
      repository: context.read<AssetSetupRepository>(),
      kind: kind,
      id: id,
      companyId: companyId,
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
  late final AssetClassDetailsProvider _provider = context
      .read<AssetClassDetailsProvider>();

  late final TabController _tabs = TabController(
    length: _provider.kind.isCategory ? 4 : 3,
    vsync: this,
  );

  AssetClassKind get _kind => _provider.kind;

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

  void _edit(AssetClassDetail record) => showAssetSheet<void>(
    context,
    _kind.isCategory
        ? AssetCategoryFormModal(
            choices: _provider.choices,
            record: record,
            onSave: _provider.update,
          )
        : AssetSubCategoryFormModal(record: record, onSave: _provider.update),
  );

  Future<void> _delete(AssetClassDetail record) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete ${_kind.label}',
      subtitle: 'Delete ${record.name}?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete() && mounted) _back();
  }

  void _history(AssetClassDetail record) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: _kind.isCategory
        ? ApiEndpoints.assetCategoryHistoryById(record.id)
        : ApiEndpoints.assetSubCategoryHistoryById(record.id),
    title: '${_kind.label} History',
    name: record.name,
  );

  void _createSubCategory() => showAssetSheet<void>(
    context,
    AssetSubCategoryFormModal(
      categoryId: _provider.id,
      onSave: _provider.createSubCategory,
    ),
  );

  Future<void> _openAsset(String id) async {
    await openAsset(id);
    if (mounted) await _provider.loadAssets();
  }

  /// A new asset filed here, with what this page already says filled in.
  Future<void> _createAsset(AssetClassDetail record) async {
    final here = AssetOption(id: record.id, label: record.name);
    final categoryId = record.categoryId;
    final id = await showAssetCreate(
      context,
      companyId: _provider.companyId,
      category: _kind.isCategory
          ? here
          : categoryId == null
          ? null
          : AssetOption(id: categoryId, label: record.categoryName ?? ''),
      subCategory: _kind.isCategory || categoryId == null
          ? null
          : AssetSubCategoryOption(
              id: record.id,
              label: record.name,
              // The category's rules win, so they come last.
              rules: assetRuleSchema([
                ...record.rules,
                ...record.inheritedRules,
              ]),
            ),
    );
    if (id == null || !mounted) return;
    await _provider.loadAssets();
    if (mounted && id.isNotEmpty && _provider.canViewAsset) {
      await _openAsset(id);
    }
  }

  void _addRule() => showAssetSheet<void>(
    context,
    AssetFieldRuleModal(
      fields: _provider.unruledFields,
      levels: _provider.choices.levels,
      onSave: (field, level) => _provider.addRule(field!, level),
    ),
  );

  void _editRule(AssetFieldRule rule) => showAssetSheet<void>(
    context,
    AssetFieldRuleModal(
      rule: rule,
      levels: _provider.choices.levels,
      onSave: (_, level) => _provider.updateRule(rule.id, level),
    ),
  );

  Future<void> _deleteRule(AssetFieldRule rule) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Field Rule',
      subtitle: 'Remove the rule for ${rule.field}?',
    );
    if (confirmed && mounted) await _provider.deleteRule(rule.id);
  }

  void _ruleHistory(AssetFieldRule rule) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: _kind.isCategory
        ? ApiEndpoints.assetCategoryFieldRequirementHistory(
            _provider.id,
            rule.id,
          )
        : ApiEndpoints.assetSubCategoryRuleHistory(_provider.id, rule.id),
    title: 'Field Rule History',
    name: rule.field,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  /// The page before there is a record to put in tabs.
  Widget _plain(Widget body) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: _back,
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
      ),
      title: Text('${_kind.label} Details'),
    ),
    body: SafeArea(child: body),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetClassDetailsProvider>();
    final record = provider.detail;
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
              _kind.feature,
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
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _back,
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: _kind.label,
          subtitle: record.name,
          actions: const [],
          controller: _tabs,
          tabs: [
            const TabHeader(title: 'Overview', icon: Icons.dashboard_outlined),
            const TabHeader(title: 'Field Rules', icon: Icons.rule_rounded),
            if (_kind.isCategory)
              const TabHeader(
                title: 'Sub Categories',
                icon: Icons.account_tree_outlined,
              ),
            const TabHeader(title: 'Assets', icon: Icons.inventory_2_outlined),
          ],
          children: [
            _tab(
              'overview',
              _overview(provider, record),
              fab: _recordFab(provider, record),
            ),
            _tab('rules', _rules(provider, record), fab: _ruleFab(provider)),
            if (_kind.isCategory)
              _tab(
                'subCategories',
                _subCategories(provider),
                fab: _subCategoryFab(provider),
              ),
            _tab('assets', _assets(provider), fab: _assetCreateFab(record)),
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

  // ── Floating buttons ──────────────────────────────────────────────────────

  Widget? _recordFab(
    AssetClassDetailsProvider provider,
    AssetClassDetail record,
  ) => assetFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canUpdate)
      ActionButton(
        icon: Icons.edit_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Edit ${_kind.label}',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete ${_kind.label}',
        onPressed: () => _delete(record),
      ),
  ]);

  Widget? _ruleFab(AssetClassDetailsProvider provider) => assetFab([
    if (provider.canViewRules &&
        provider.canCreateRule &&
        provider.unruledFields.isNotEmpty)
      ActionButton(
        icon: Icons.add_rounded,
        tooltip: 'Add Field Rule',
        onPressed: _addRule,
      ),
  ]);

  Widget? _subCategoryFab(AssetClassDetailsProvider provider) => assetFab([
    if (provider.canCreateSubCategory)
      ActionButton(
        icon: Icons.add_rounded,
        tooltip: 'New Sub Category',
        onPressed: _createSubCategory,
      ),
  ]);

  Widget? _assetCreateFab(AssetClassDetail record) => assetFab([
    if (_provider.canCreateAsset)
      ActionButton(
        icon: Icons.add_rounded,
        tooltip: 'New Asset',
        onPressed: () => _createAsset(record),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  Widget _overview(
    AssetClassDetailsProvider provider,
    AssetClassDetail record,
  ) {
    String percent(double? value) => value == null
        ? '—'
        : '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2)}%';
    const margin = EdgeInsets.fromLTRB(16, 0, 16, 12);
    final theme = Theme.of(context);
    final hasDescription = record.description.trim().isNotEmpty;

    return assetCardsSliver([
      InfoCardDetailed(
        margin: margin,
        icon: Icons.category_outlined,
        color: AppTheme.secondaryColor,
        title: '${_kind.label} Overview',
        rows: [
          InfoRow(
            icon: Icons.label_outline_rounded,
            label: 'Name',
            value: record.name,
          ),
          InfoRow(
            icon: Icons.qr_code_2_rounded,
            label: 'Code',
            value: record.code.isEmpty ? '—' : record.code,
          ),
          if (record.categoryName != null)
            InfoRow(
              icon: Icons.account_tree_outlined,
              label: 'Category',
              value: record.categoryName,
            ),
        ],
      ),
      InfoCardDetailed(
        margin: margin,
        icon: Icons.notes_rounded,
        color: Colors.blueGrey,
        title: 'Description',
        rows: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: Text(
                hasDescription
                    ? record.description
                    : 'No description provided.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: hasDescription
                      ? null
                      : theme.textTheme.labelLarge?.color,
                ),
              ),
            ),
          ),
        ],
      ),
      if (_kind.isCategory)
        InfoCardDetailed(
          margin: margin,
          icon: Icons.trending_down_rounded,
          color: Colors.teal,
          title: 'Depreciation Defaults',
          rows: [
            InfoRow(
              icon: Icons.check_circle_outline_rounded,
              label: 'Depreciable',
              value: record.isDepreciable ? 'Yes' : 'No',
            ),
            InfoRow(
              icon: Icons.functions_rounded,
              label: 'Method',
              value: assetChoiceLabel(
                provider.choices.depreciationMethods,
                record.method,
              ),
            ),
            InfoRow(
              icon: Icons.schedule_rounded,
              label: 'Useful Life',
              value: record.usefulLifeMonths == null
                  ? '—'
                  : assetCount(record.usefulLifeMonths!, 'month'),
            ),
            InfoRow(
              icon: Icons.savings_outlined,
              label: 'Residual Value',
              value: percent(record.residualPercent),
            ),
            if (record.rate != null)
              InfoRow(
                icon: Icons.percent_rounded,
                label: 'Annual Rate',
                value: percent(record.rate),
              ),
            InfoRow(
              icon: Icons.event_outlined,
              label: 'Convention',
              value: assetChoiceLabel(
                provider.choices.conventions,
                record.convention,
              ),
            ),
          ],
        ),
    ]);
  }

  // ── Field rules ───────────────────────────────────────────────────────────

  Widget _ruleCard(
    AssetFieldRule rule, [
    List<AssetAction> actions = const [],
  ]) => AssetCard(
    title: rule.field,
    actions: actions,
    chips: [
      GenericChip(
        label: assetChoiceLabel(const {}, rule.level),
        color: switch (rule.level) {
          'REQUIRED' => AppTheme.dangerColor,
          'OPTIONAL' => Colors.teal,
          _ => Colors.blueGrey,
        },
      ),
    ],
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _rules(AssetClassDetailsProvider provider, AssetClassDetail record) {
    if (!provider.canViewRules) {
      return assetCentredSliver(
        const AssetMessage(
          icon: Icons.lock_outline_rounded,
          text: 'You do not have permission to see field rules.',
        ),
      );
    }
    final inherited = record.inheritedRules;
    if (record.rules.isEmpty && inherited.isEmpty) {
      return assetCentredSliver(
        const AssetMessage(
          icon: Icons.rule_rounded,
          text: 'No field rules yet. Assets are asked for no extra fields.',
        ),
      );
    }
    return assetCardsSliver([
      for (final rule in record.rules)
        _ruleCard(rule, [
          if (provider.canUpdateRule)
            (
              icon: Icons.edit_rounded,
              label: 'Edit',
              onTap: () => _editRule(rule),
            ),
          if (provider.canViewRuleHistory)
            (
              icon: Icons.history_rounded,
              label: 'View History',
              onTap: () => _ruleHistory(rule),
            ),
          if (provider.canDeleteRule)
            (
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              onTap: () => _deleteRule(rule),
            ),
        ]),
      if (inherited.isNotEmpty) ...[
        _heading('Inherited from ${record.categoryName ?? 'the category'}'),
        for (final rule in inherited) _ruleCard(rule),
      ],
    ]);
  }

  // ── Sub categories and assets ─────────────────────────────────────────────

  Widget _list<T>(
    AssetTabList<T> list, {
    required String emptyText,
    required IconData emptyIcon,
    required VoidCallback onRetry,
    required VoidCallback onLoadMore,
    required Widget Function(T item) card,
  }) => switch (list.status) {
    DataUiStatus.initial || DataUiStatus.loading => assetCentredSliver(
      const CircularProgressIndicator(),
    ),
    DataUiStatus.error => assetCentredSliver(
      AssetMessage(
        icon: Icons.error_outline_rounded,
        text: list.error!,
        onRetry: onRetry,
      ),
    ),
    DataUiStatus.empty => assetCentredSliver(
      AssetMessage(icon: emptyIcon, text: emptyText),
    ),
    _ => assetCardsSliver([
      for (final item in list.items) card(item),
      if (list.page.hasMore)
        Center(
          child: list.isLoadingMore
              ? const Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(),
                )
              : TextButton(
                  onPressed: onLoadMore,
                  child: const Text('Load More'),
                ),
        ),
    ]),
  };

  Widget _subCategories(AssetClassDetailsProvider provider) => _list(
    provider.subCategories,
    emptyText: 'This category has no sub categories.',
    emptyIcon: Icons.account_tree_outlined,
    onRetry: provider.loadSubCategories,
    onLoadMore: provider.loadMoreSubCategories,
    card: (row) => AssetClassCard(
      row: row,
      onTap: () async {
        await openAssetClass(
          AssetClassKind.subCategory,
          row.id,
          provider.companyId,
        );
        if (mounted) await provider.loadSubCategories();
      },
    ),
  );

  Widget _assets(AssetClassDetailsProvider provider) => _list(
    provider.assets,
    emptyText: 'No assets are filed here yet.',
    emptyIcon: Icons.inventory_2_outlined,
    onRetry: provider.loadAssets,
    onLoadMore: provider.loadMoreAssets,
    card: (asset) => AssetCard(
      title: asset.name,
      subtitle: [asset.code, ?asset.subCategoryName].join(' · '),
      onTap: provider.canViewAsset ? () => _openAsset(asset.id) : null,
      chips: [
        if (asset.status.isNotEmpty)
          GenericChip(
            label: assetChoiceLabel(const {}, asset.status),
            color: assetStatusColor(asset.status),
          ),
      ],
      lines: [
        if (asset.location != null)
          (Icons.location_on_outlined, asset.location!),
        if (asset.custodian != null)
          (Icons.person_outline_rounded, asset.custodian!),
      ],
    ),
  );
}
