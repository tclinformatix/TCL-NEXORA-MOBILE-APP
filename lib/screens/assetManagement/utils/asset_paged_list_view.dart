import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/permission_models.dart';
import '../../../models/utils_company_model.dart';
import '../../../providers/assetManagementProviders/asset_paged_list_provider.dart';
import '../../../routes/app_navigation.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/feature_filter_drawer.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/expandable_fab.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/general/pagination_navigation_widget.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../app_shell.dart';
import 'asset_setup_widgets.dart';

/// The page around an [AssetPagedListProvider]: app bar with search, filter
/// drawer, the cards, and the pagination bar.
class AssetPagedListView<T, P extends AssetPagedListProvider<T>>
    extends StatefulWidget {
  final String route;
  final String title;
  final String searchHint;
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
  final Widget Function(P provider, T row) card;

  /// Shown above the cards once there are some, such as a list's totals.
  final Widget? Function(P provider)? header;

  const AssetPagedListView({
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
    required this.card,
    this.header,
  });

  @override
  State<AssetPagedListView<T, P>> createState() =>
      _AssetPagedListViewState<T, P>();
}

class _AssetPagedListViewState<T, P extends AssetPagedListProvider<T>>
    extends State<AssetPagedListView<T, P>> {
  late final P _provider = context.read<P>();

  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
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
    _jumpController.dispose();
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();

    return AppShell(
      currentRoute: widget.route,
      endDrawer: _drawer(),
      bottomNavBar: provider.rows.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage,
              totalPages: provider.totalPages,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: () => provider.jumpToPage(provider.currentPage - 1),
              onNext: () => provider.jumpToPage(provider.currentPage + 1),
              onFirst: () => provider.jumpToPage(1),
              onLast: () => provider.jumpToPage(provider.totalPages),
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.utilsStatus != DataUiStatus.loaded
          ? null
          : assetFab(widget.actions(provider)),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            key: PageStorageKey(widget.route),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: widget.title,
                subtitle: provider.company?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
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
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                      onChanged: (v) => _onSearchChanged(v ?? ''),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
              ..._body(provider),
            ],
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
        assetCentredSliver(
          NoPermissionDialog(requiredPermission: widget.viewPermission),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        assetCentredSliver(
          AssetMessage(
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
        assetCentredSliver(
          AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.listError!,
            onRetry: provider.fetch,
          ),
        ),
      ],
      DataUiStatus.empty => [
        assetCentredSliver(
          AssetMessage(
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
          padding: const EdgeInsets.only(top: 4, bottom: 72),
          sliver: SliverList.builder(
            itemCount: provider.rows.length,
            itemBuilder: (context, index) =>
                widget.card(provider, provider.rows[index]),
          ),
        ),
      ],
    };
  }
}
