import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../providers/common/erp_paged_list_provider.dart';
import '../../routes/app_navigation.dart';
import '../../utils/common_primitives.dart';
import '../filters/company_filter_dropdown.dart';
import '../filters/entity_filter_dropdown.dart';
import '../filters/feature_filter_drawer.dart';
import '../forms/custom_text_form_field.dart';
import '../general/custom_sliver_app_bar.dart';
import '../general/details_app_bar_actions.dart';
import '../general/expandable_fab.dart';
import '../general/no_permission.dart';
import '../general/infinite_scroll.dart';
import '../general/selection_mode_widgets.dart';
import '../loaders/skeleton/generic_skeleton_loaders.dart';
import '../../screens/app_shell.dart';
import 'erp_widgets.dart';

/// What an [ErpPagedListView] shows while its rows are being ticked: the count
/// in place of the title and its actions, the select-all row under the search,
/// and [actions] in place of the floating button. The cards wrap themselves in
/// a [SelectableListItem].
class ErpListSelection {
  final int selected;
  final int selectable;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onCancel;

  /// The bulk action buttons.
  final List<Widget> actions;

  const ErpListSelection({
    required this.selected,
    required this.selectable,
    required this.onToggleSelectAll,
    required this.onCancel,
    required this.actions,
  });
}

/// The page around an [ErpPagedListProvider]: app bar with search, filter
/// drawer, and the cards, which load more as the list scrolls.
class ErpPagedListView<T, P extends ErpPagedListProvider<T>>
    extends StatefulWidget {
  final String route;
  final String title;

  /// Null for a list the server cannot search: there is then no search box,
  /// and the filters open from the app bar.
  final String? searchHint;
  final IconData emptyIcon;
  final String emptyText;
  final String filteredEmptyText;

  /// Whether the user may see the list, and what to ask for when not.
  final bool Function(P provider) canView;
  final PermissionCheckRequest viewPermission;

  /// The search controllers of the drawer's dropdowns, by any name. This view
  /// clears them on reset and carries them across back navigation.
  final Map<String, TextEditingController> pickers;

  /// The drawer's dropdowns under the company one.
  final List<Widget> Function(P provider, double width) filters;

  final List<ActionButton> Function(P provider) actions;

  /// The app bar's actions, such as one opening the list's summary. More than
  /// three fold into one menu ([buildDetailsAppBarActions]).
  final List<DetailsBarAction> Function(P provider)? appBarActions;

  /// Null outside selection mode, and on a list without one.
  final ErpListSelection? Function(P provider)? selection;
  final Widget Function(P provider, T row) card;

  /// Shown above the cards once there are some, such as a list's totals.
  final Widget? Function(P provider)? header;

  const ErpPagedListView({
    super.key,
    required this.route,
    required this.title,
    required this.searchHint,
    required this.emptyIcon,
    required this.emptyText,
    required this.filteredEmptyText,
    required this.canView,
    required this.viewPermission,
    required this.pickers,
    required this.filters,
    required this.actions,
    this.appBarActions,
    this.selection,
    required this.card,
    this.header,
  });

  @override
  State<ErpPagedListView<T, P>> createState() => _ErpPagedListViewState<T, P>();
}

class _ErpPagedListViewState<T, P extends ErpPagedListProvider<T>>
    extends State<ErpPagedListView<T, P>> {
  late final P _provider = context.read<P>();

  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Back navigation returning here brings the user's filters back.
      final restored = AppNavigation.bindRestorable(
        context,
        _provider,
        extra: () => {'picks': captureFilterPicks(widget.pickers)},
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], widget.pickers);
      }
      _load();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _provider.checkPermissions(context);
    if (!mounted || !widget.canView(_provider)) return;
    await _provider.loadUtils();
    if (!mounted) return;
    await _provider.fetch();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 800),
      () => _provider.search(value),
    );
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    _provider.search('');
  }

  void _clearPickers() {
    for (final controller in widget.pickers.values) {
      controller.clear();
    }
  }

  Widget _filterIcon(P provider) => Badge(
    isLabelVisible: provider.activeFilterCount > 0,
    label: Text('${provider.activeFilterCount}'),
    child: const Icon(Icons.filter_alt_rounded),
  );

  Widget _searchBox(BuildContext context, P provider, bool selecting) =>
      Padding(
        padding: EdgeInsets.fromLTRB(16, 6, 16, selecting ? 4 : 8),
        child: CustomTextFormField(
          controller: _searchController,
          hint: widget.searchHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          suffixIcon: IconButton(
            tooltip: 'Filters',
            onPressed: () => Scaffold.of(context).openEndDrawer(),
            icon: _filterIcon(provider),
          ),
          onChanged: (v) => _onSearchChanged(v ?? ''),
          maxLines: 1,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();
    final searchable = widget.searchHint != null;
    final selection = widget.selection?.call(provider);
    final selecting = selection != null;

    return AppShell(
      currentRoute: widget.route,
      endDrawer: _drawer(),
      floatingActionButton: selection != null
          ? BulkActionBar(actions: selection.actions)
          : provider.utilsStatus != DataUiStatus.loaded
          ? null
          : erpFab(widget.actions(provider)),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: InfiniteScroll(
            list: provider.list,
            child: CustomScrollView(
              key: PageStorageKey(widget.route),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: selection == null
                      ? widget.title
                      : '${selection.selected} Selected',
                  subtitle: selecting ? null : provider.company?.companyName,
                  actions: selecting
                      ? const []
                      : [
                          ...buildDetailsAppBarActions(
                            actions:
                                widget.appBarActions?.call(provider) ??
                                const [],
                          ),
                          if (!searchable && widget.canView(provider))
                            IconButton(
                              tooltip: 'Filters',
                              onPressed: () =>
                                  Scaffold.of(context).openEndDrawer(),
                              icon: _filterIcon(provider),
                            ),
                        ],
                  appBarBottomWidget: !searchable && !selecting
                      ? null
                      : PreferredSize(
                          preferredSize: Size.fromHeight(
                            searchable
                                ? listHeaderHeight(selecting: selecting)
                                : selectionModeBarHeight,
                          ),
                          child: Column(
                            children: [
                              if (searchable)
                                _searchBox(context, provider, selecting),
                              if (selection != null)
                                SelectionModeBar(
                                  selectedCount: selection.selected,
                                  selectableCount: selection.selectable,
                                  onToggleSelectAll:
                                      selection.onToggleSelectAll,
                                  onCancel: selection.onCancel,
                                ),
                            ],
                          ),
                        ),
                ),
                ..._body(provider),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _drawer() => LayoutBuilder(
    builder: (context, constraints) {
      final double width = constraints.maxWidth > 600
          ? 300
          : constraints.maxWidth;
      return ListenableBuilder(
        listenable: Listenable.merge([_provider, _provider.options]),
        builder: (context, _) => FeatureFilterDrawer(
          width: width,
          maxHeight: constraints.maxHeight,
          utilsStatus: _provider.utilsStatus,
          utilsError: _provider.utilsError,
          skeletonItemCount: 5,
          onReset: () {
            _searchDebounce?.cancel();
            _searchController.clear();
            _clearPickers();
            _provider.resetFilters();
            setState(() {});
          },
          children: [
            CompanyFilterDropdown<UtilsCompanyModel>(
              isDense: true,
              width: width,
              defaultValue: 'Select company',
              items: _provider.choices.companies,
              displayText: (c) => c.companyName,
              idOf: (c) => c.id,
              selectedId: _provider.companyId,
              filterLocally: true,
              onChanged: (id) {
                _clearPickers();
                _provider.selectCompany(id as String?);
              },
            ),
            ...widget.filters(_provider, width),
          ],
        ),
      );
    },
  );

  List<Widget> _body(P provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!widget.canView(provider)) {
      return [
        erpCentredSliver(
          NoPermissionDialog(requiredPermission: widget.viewPermission),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        erpCentredSliver(
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: provider.utilsError!,
            onRetry: _load,
          ),
        ),
      ];
    }
    return switch (provider.listStatus) {
      DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
      DataUiStatus.error => [
        erpCentredSliver(
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: provider.listError!,
            onRetry: provider.fetch,
          ),
        ),
      ],
      DataUiStatus.empty => [
        erpCentredSliver(
          ErpMessage(
            icon: widget.emptyIcon,
            text: provider.hasActiveFilters
                ? widget.filteredEmptyText
                : widget.emptyText,
          ),
        ),
      ],
      _ => [
        if (widget.header?.call(provider) case final header?)
          SliverToBoxAdapter(child: header),
        SliverPadding(
          padding: const EdgeInsets.only(top: 4),
          sliver: SliverList.builder(
            itemCount: provider.rows.length,
            itemBuilder: (context, index) =>
                widget.card(provider, provider.rows[index]),
          ),
        ),
        PagedListFooter(list: provider.list),
      ],
    };
  }
}
