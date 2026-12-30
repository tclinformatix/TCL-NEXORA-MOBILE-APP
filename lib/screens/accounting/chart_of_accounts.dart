import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/accounting/chart_of_accounts_models.dart';
import '../../models/permission_models.dart';
import '../../providers/accounting/chart_of_accounts_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

/// The chart of accounts of one company, read-only: the mother COA and each
/// entity's COA as trees that open one level at a time, with its PDF, Excel
/// and JSON export.
class ChartOfAccounts extends StatefulWidget {
  const ChartOfAccounts({super.key});

  @override
  State<ChartOfAccounts> createState() => _ChartOfAccountsState();
}

/// A visible row: an account, its depth, or a group heading.
typedef _Row = ({AccountTreeNode? node, int depth, String? heading});

class _ChartOfAccountsState extends State<ChartOfAccounts> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<ChartOfAccountsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    _search.clear();
    await provider.load(force: true);
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) context.read<ChartOfAccountsProvider>().search(text);
    });
  }

  List<_Row> _rows(ChartOfAccountsProvider provider) {
    final rows = <_Row>[];
    // A node is shown once, so a cycle in the data cannot loop forever.
    final seen = <String>{};
    void walk(AccountTreeNode node, int depth) {
      if (!seen.add(node.id)) return;
      rows.add((node: node, depth: depth, heading: null));
      if (!provider.isExpanded(node.id)) return;
      for (final child
          in provider.childrenOf(node.id) ?? const <AccountTreeNode>[]) {
        walk(child, depth + 1);
      }
    }

    final roots = provider.roots;
    if (roots.motherCoa.isNotEmpty) {
      rows.add((node: null, depth: 0, heading: 'Mother COA'));
      for (final n in roots.motherCoa) {
        walk(n, 0);
      }
    }
    for (final entry in roots.entityCoa.entries) {
      if (entry.value.isEmpty) continue;
      final first = entry.value.first;
      rows.add((
        node: null,
        depth: 0,
        heading: first.coaEntityName ?? first.coaEntityType ?? 'Entity COA',
      ));
      for (final n in entry.value) {
        walk(n, 0);
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChartOfAccountsProvider>();

    return AppShell(
      currentRoute: AppRoutes.accountingChartOfAccounts,
      endDrawer: _buildFilters(),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Chart of Accounts',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  if (provider.hasViewPermission &&
                      provider.selectedCompanyUuid != null &&
                      provider.exportFormats.isNotEmpty)
                    _exportMenu(provider),
                  IconButton(
                    tooltip: 'Chart of Accounts Filters',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    icon: const Icon(Icons.filter_alt_rounded),
                  ),
                ],
              ),
              if (!provider.hasViewPermission)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.chartOfAccounts,
                      PermissionAction.view,
                    ),
                  ),
                )
              else ...[
                if (provider.selectedCompanyUuid != null) _searchField(),
                ..._body(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _exportMenu(ChartOfAccountsProvider provider) {
    if (provider.isExporting) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return PopupMenuButton<ChartOfAccountsExportFormat>(
      tooltip: 'Export Chart of Accounts',
      icon: const Icon(Icons.file_download_outlined),
      onSelected: (format) => provider.export(format, search: _search.text),
      itemBuilder: (context) => [
        for (final format in provider.exportFormats)
          PopupMenuItem(value: format, child: Text(format.label)),
      ],
    );
  }

  Widget _searchField() {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      sliver: SliverToBoxAdapter(
        child: TextField(
          controller: _search,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Search by account name or code',
            suffixIcon: ValueListenableBuilder(
              valueListenable: _search,
              builder: (context, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        _debounce?.cancel();
                        context.read<ChartOfAccountsProvider>().search('');
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(ChartOfAccountsProvider provider) {
    if (provider.companiesStatus == DataUiStatus.loading ||
        provider.treeStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 8, itemHeight: 56),
        ),
      ];
    }
    if (provider.companiesStatus == DataUiStatus.error) {
      return [
        _message(
          Icons.error_outline_rounded,
          'Could not load companies',
          provider.companiesError,
        ),
      ];
    }
    if (provider.selectedCompanyUuid == null) {
      return [
        _message(
          Icons.apartment_rounded,
          'No Company Selected',
          'Select a company to see its chart of accounts.',
        ),
      ];
    }
    if (provider.treeStatus == DataUiStatus.error) {
      return [
        _message(
          Icons.error_outline_rounded,
          'Could not load accounts',
          provider.treeError,
        ),
      ];
    }
    if (provider.treeStatus == DataUiStatus.empty) {
      return [
        provider.searchMode || provider.accountType != null
            ? _message(
                Icons.search_off_rounded,
                'No Matching Accounts',
                provider.searchMode
                    ? 'No account name or code contains "${provider.query}".'
                    : 'No account is of the selected type.',
              )
            : _message(
                Icons.account_tree_rounded,
                'No Accounts Yet',
                'This company has no chart of accounts yet. Set it up from the web app.',
              ),
      ];
    }
    final rows = _rows(provider);
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 64),
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final row = rows[i];
            if (row.heading != null) return _heading(row.heading!);
            return _AccountRow(node: row.node!, depth: row.depth);
          },
        ),
      ),
    ];
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
  );

  Widget _message(IconData icon, String title, String? detail) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 60),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              if (detail != null) ...[
                const SizedBox(height: 8),
                Text(
                  detail,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    const allTypes = 'All Account Types';
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<ChartOfAccountsProvider>(
          builder: (context, provider, _) {
            final names =
                provider.companies
                    .map((e) => e.name)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();
            final types = provider.accountTypes.where(
              (t) => t.toUpperCase() == provider.accountType,
            );
            final hasCompany = provider.selectedCompanyUuid != null;
            return FeatureFilterDrawer(
              title: 'Chart of Accounts Filters',
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.companiesStatus,
              utilsError: provider.companiesError ?? 'Failed to load companies',
              onReset: provider.hasFilters
                  ? () {
                      _debounce?.cancel();
                      _search.clear();
                      provider.resetFilters();
                    }
                  : null,
              children: [
                SearchableDropdown(
                  isDense: false,
                  label: 'Company',
                  icon: Icons.apartment_rounded,
                  width: width,
                  defaultValue: 'Select Company',
                  selectedValue: provider.selectedCompany?.name,
                  values: names,
                  onChanged: (value) {
                    _debounce?.cancel();
                    _search.clear();
                    final match = provider.companies.where(
                      (c) => c.name == value,
                    );
                    provider.selectCompany(
                      match.isEmpty ? null : match.first.id,
                    );
                  },
                ),
                SearchableDropdown(
                  isDense: false,
                  label: 'Account Type',
                  icon: Icons.category_outlined,
                  width: width,
                  enabled: hasCompany,
                  defaultValue: allTypes,
                  selectedValue: types.isEmpty ? null : types.first,
                  values: provider.accountTypes,
                  onChanged: (value) => provider.setAccountType(
                    value == null || value == allTypes
                        ? null
                        : value.toUpperCase(),
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Show Inactive Accounts',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: provider.showInactive,
                  onChanged: hasCompany ? provider.setShowInactive : null,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _AccountRow extends StatelessWidget {
  final AccountTreeNode node;
  final int depth;

  const _AccountRow({required this.node, required this.depth});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChartOfAccountsProvider>();
    final theme = Theme.of(context);
    final expanded = provider.isExpanded(node.id);
    final loading = provider.isLoadingChildren(node.id);
    final error = provider.childErrorOf(node.id);

    final Widget lead = loading
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : node.hasChildren
        ? Icon(
            expanded ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
          )
        : const SizedBox(width: 24);

    return Padding(
      padding: EdgeInsetsDirectional.only(start: 16.0 * depth),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: node.hasChildren && !loading
            ? () => provider.toggle(node)
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              lead,
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: node.isHeader || node.isMatch
                            ? FontWeight.bold
                            : null,
                        color: node.isActive ? null : theme.disabledColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (node.code.isNotEmpty)
                          GenericChip(
                            label: node.code,
                            color: AppTheme.primaryColor,
                          ),
                        if (node.accountType.isNotEmpty)
                          GenericChip(
                            label: node.accountType,
                            color: AppTheme.secondaryColor,
                          ),
                        if (!node.isActive)
                          GenericChip(
                            label: 'Inactive',
                            color: theme.disabledColor,
                          ),
                      ],
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          error,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
