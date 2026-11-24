import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/messFoodingProviders/mess_fooding_entry_provider_base.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../leaveManagement/utils/leave_filter_date_field.dart';
import 'utils/mess_fooding_utils.dart';

/// What a row's menu can do. A callback is null when the user may not do it (no
/// permission, or the header is no longer a draft); the menu is absent when none
/// is allowed.
class MessFoodingEntryCardActions {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const MessFoodingEntryCardActions({
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  bool get hasAny =>
      onEdit != null || onDelete != null || onViewHistory != null;
}

/// An extra floating action of a tab (the collections' bulk upload).
class MessFoodingTabAction {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  const MessFoodingTabAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });
}

/// A header's entry list as a tab of its details page — the shared shape of the
/// Disbursements and Collections tabs: a search field with a filter button
/// (a date range, in a bottom sheet), an optional summary above the list,
/// pagination, and the floating actions to add an entry, open the model history
/// and anything extra.
///
/// It is its own nested `Scaffold` (per-tab FAB / pagination bar) and drives an
/// app-wide [MessFoodingEntryProviderBase]: it resets it, tells it which header
/// it shows, checks the permissions and loads. Whether the rows can be changed
/// is [canEditHeader] — the header's own `can_edit`, since the list response's
/// `can_update` is false for an empty list, exactly when the first entry is
/// added.
class MessFoodingEntryTab<T, P extends MessFoodingEntryProviderBase<T>>
    extends StatefulWidget {
  final int headerId;
  final int companyId;
  final bool canEditHeader;

  /// `Disbursements`, `Collection Records`.
  final String title;

  /// Words for the tab's own strings: `disbursement`, `collection record`
  /// (in a sentence) and `Disbursement`, `Collection Record` (as a title).
  final String entryName;
  final String entryTitle;
  final String searchHint;
  final IconData emptyIcon;

  /// The feature whose `view` permission the tab needs.
  final String permissionFeature;

  /// The feature's model-history endpoint and what the history is of.
  final String modelHistoryEndpoint;
  final String modelHistoryName;

  /// A one-line description of a row, for the delete dialog and the history
  /// header.
  final String Function(T item) describe;
  final int Function(T item) idOf;

  /// Opens the create (`initial` null) or edit form and answers its payload.
  final Future<Map<String, dynamic>?> Function(BuildContext context, T? initial)
  openForm;

  /// One row.
  final Widget Function(
    BuildContext context,
    T item,
    MessFoodingEntryCardActions actions,
  )
  itemBuilder;

  /// Shown between the search field and the list, when there is something.
  final Widget Function(BuildContext context, P provider)? summaryBuilder;

  /// More floating actions, shown only while the header can be edited.
  final List<MessFoodingTabAction> Function(BuildContext context, P provider)?
  extraActionsBuilder;

  /// Called after a change, so the page behind refreshes its summary.
  final Future<void> Function() onChanged;

  const MessFoodingEntryTab({
    super.key,
    required this.headerId,
    required this.companyId,
    required this.canEditHeader,
    required this.title,
    required this.entryName,
    required this.entryTitle,
    required this.searchHint,
    required this.emptyIcon,
    required this.permissionFeature,
    required this.modelHistoryEndpoint,
    required this.modelHistoryName,
    required this.describe,
    required this.idOf,
    required this.openForm,
    required this.itemBuilder,
    required this.onChanged,
    this.summaryBuilder,
    this.extraActionsBuilder,
  });

  @override
  State<MessFoodingEntryTab<T, P>> createState() =>
      _MessFoodingEntryTabState<T, P>();
}

class _MessFoodingEntryTabState<T, P extends MessFoodingEntryProviderBase<T>>
    extends State<MessFoodingEntryTab<T, P>> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<P>();
    provider.resetState();
    provider.attach(headerId: widget.headerId, companyId: widget.companyId);
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchItems();
  }

  Future<void> _refresh() async {
    final provider = context.read<P>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchItems(page: provider.currentPage);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<P>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<P>().clearSearch();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _create() async {
    final provider = context.read<P>();
    final payload = await widget.openForm(context, null);
    if (payload == null || !mounted) return;
    if (await provider.createItem(payload)) await widget.onChanged();
  }

  Future<void> _edit(T item) async {
    final provider = context.read<P>();
    final payload = await widget.openForm(context, item);
    if (payload == null || !mounted) return;
    if (await provider.updateItem(widget.idOf(item), payload)) {
      await widget.onChanged();
    }
  }

  void _confirmDelete(T item) {
    final provider = context.read<P>();
    var busy = false;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete ${widget.entryTitle}',
        subtitle: 'Are you sure you want to delete this ${widget.entryName}?',
        content: Text(
          widget.describe(item),
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          if (await provider.deleteItem(widget.idOf(item)) && mounted) {
            await widget.onChanged();
          }
        },
      ),
    );
  }

  void _openHistory(T item) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<P>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.idOf(item), force: true),
          title: '${widget.entryTitle} History',
          moduleHeaderWidget: Text(
            widget.describe(item),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyByIdStatus,
          error: provider.historyByIdError,
        ),
      ),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AuditHistoryModal(
        baseEndpoint: widget.modelHistoryEndpoint,
        fallbackModelName: widget.modelHistoryName,
        backend: BackendSource.hrm,
        extraQueryParams: {
          'company_id': widget.companyId,
          'mess_fooding_header_id': widget.headerId,
        },
      ),
    );
  }

  void _openFilters() {
    showFeatureFilterBottomSheet(
      context,
      builder: (_) => Consumer<P>(
        builder: (context, provider, _) => FeatureFilterBottomSheet(
          title: '${widget.title} Filters',
          utilsStatus: DataUiStatus.loaded,
          skeletonItemCount: 2,
          onReset: () {
            provider.resetFilters();
            setState(() {
              _startDateController.clear();
              _endDateController.clear();
              _searchController.clear();
            });
          },
          children: [
            LeaveFilterDateField(
              controller: _startDateController,
              label: 'Start Date',
              selectedDate: DateTime.tryParse(provider.startDate ?? ''),
              onChanged: (date) => provider.selectStartDate(
                date == null ? null : messFoodingApiDate(date),
              ),
            ),
            LeaveFilterDateField(
              controller: _endDateController,
              label: 'End Date',
              selectedDate: DateTime.tryParse(provider.endDate ?? ''),
              onChanged: (date) => provider.selectEndDate(
                date == null ? null : messFoodingApiDate(date),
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
    final provider = context.watch<P>();
    final loading = provider.listStatus == DataUiStatus.loading;
    final hasItems = provider.items.isNotEmpty;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider),
      bottomNavigationBar:
          hasItems &&
              provider.currentPage != null &&
              provider.totalPages != null
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage!,
              totalPages: provider.totalPages!,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: loading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _searchField(context, provider)),
            if (provider.permissionStatus == DataUiStatus.initial ||
                provider.permissionStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 6, itemHeight: 90),
              )
            else if (!provider.hasViewPermission)
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    widget.permissionFeature,
                    PermissionAction.view,
                  ),
                ),
              )
            else ...[
              if (widget.summaryBuilder != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: widget.summaryBuilder!(context, provider),
                  ),
                ),
              if (loading && !hasItems)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 6, itemHeight: 90),
                )
              else if (provider.listStatus == DataUiStatus.error)
                _message(provider.listError ?? 'Failed to load the list')
              else if (provider.listStatus == DataUiStatus.empty)
                _emptyView(context, provider)
              else if (hasItems)
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 96),
                  sliver: SliverList.builder(
                    itemCount: provider.items.length,
                    itemBuilder: (context, index) {
                      final item = provider.items[index];
                      return widget.itemBuilder(
                        context,
                        item,
                        _actionsFor(provider, item),
                      );
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  MessFoodingEntryCardActions _actionsFor(P provider, T item) {
    return MessFoodingEntryCardActions(
      onEdit: widget.canEditHeader && provider.hasUpdatePermission
          ? () => _edit(item)
          : null,
      onDelete: widget.canEditHeader && provider.hasDeletePermission
          ? () => _confirmDelete(item)
          : null,
      onViewHistory: provider.hasAuditViewPermission
          ? () => _openHistory(item)
          : null,
    );
  }

  Widget _searchField(BuildContext context, P provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: CustomTextFormField(
        controller: _searchController,
        hint: widget.searchHint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffix: _searchController.text.isNotEmpty
            ? IconButton(
                onPressed: _clearSearch,
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        suffixIcon: IconButton(
          tooltip: '${widget.title} Filters',
          onPressed: _openFilters,
          icon: Badge(
            isLabelVisible: provider.activeFilterCount > 0,
            label: Text('${provider.activeFilterCount}'),
            child: const Icon(Icons.filter_alt_rounded),
          ),
        ),
        onChanged: (v) => _onSearchChanged(v ?? ''),
        maxLines: 1,
      ),
    );
  }

  Widget? _buildFab(BuildContext context, P provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading && provider.items.isEmpty) {
      return null;
    }

    final actions = <MessFoodingTabAction>[
      if (provider.hasAuditViewModelPermission)
        MessFoodingTabAction(
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View ${widget.title} History',
          onPressed: _openModelHistory,
        ),
      if (widget.canEditHeader)
        ...?widget.extraActionsBuilder?.call(context, provider),
      if (widget.canEditHeader && provider.hasCreatePermission)
        MessFoodingTabAction(
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Add ${widget.entryTitle}',
          onPressed: _create,
        ),
    ];
    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(
      distance: actions.length == 2 ? 70 : 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _emptyView(BuildContext context, P provider) {
    final isFiltered = provider.hasActiveFilters;
    final theme = Theme.of(context);
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : widget.emptyIcon,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No ${widget.title} Found',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No ${widget.entryName}s have been added to this header yet.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  widget.canEditHeader &&
                  provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: Text('Add ${widget.entryTitle}'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
