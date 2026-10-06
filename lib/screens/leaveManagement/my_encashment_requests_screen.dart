import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/leaveManagementProviders/my_encashment_requests_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/my_encashment_request_form_modal.dart';
import 'utils/my_encashment_widgets.dart';

/// The signed-in employee's leave-encashment requests: a year summary card
/// (what can be encashed, at what rate, why not) above the paginated list, with
/// Status / Year filters and a create action.
///
/// Update, submit and cancel live on the details page only, so a freshly
/// created request (a Draft) opens straight into it.
class MyEncashmentRequestsScreen extends StatefulWidget {
  const MyEncashmentRequestsScreen({super.key});

  @override
  State<MyEncashmentRequestsScreen> createState() =>
      _MyEncashmentRequestsScreenState();
}

class _MyEncashmentRequestsScreenState
    extends State<MyEncashmentRequestsScreen> {
  final _jumpController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyEncashmentRequestsProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MyEncashmentRequestsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openDetails(int requestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.myEncashmentRequestDetails,
      arguments: requestId,
    );
  }

  Future<void> _openCreateModal() async {
    final provider = context.read<MyEncashmentRequestsProvider>();
    final result = await showModalBottomSheet<MyEncashmentFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyEncashmentRequestFormModal.create(
        loadEncashable: provider.fetchEncashableForCreate,
      ),
    );
    if (result == null || !mounted) return;
    final createdId = await provider.createRequest(
      numberOfDays: result.numberOfDays,
      employeeComments: result.employeeComments,
    );
    if (createdId == null || !mounted) return;
    _openDetails(createdId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEncashmentRequestsProvider>();
    return AppShell(
      currentRoute: AppRoutes.myEncashmentRequests,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isEmpty
          ? null
          : PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            ),
      floatingActionButton: _buildFab(provider),
      child: Builder(
        builder: (context) {
          final canEncash = context.read<MyEncashmentRequestsProvider>().encashable?.canEncash;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'My Encashment Requests',
                  actions: [
                    IconButton(
                      tooltip: 'Encashment Summary',
                      onPressed: _openSummaryDialog,
                      icon: Icon(
                        Icons.account_balance_wallet_outlined,
                        color: canEncash == null ? null : canEncash ? Colors.green : Colors.orange,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),
                ..._buildBody(provider),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(MyEncashmentRequestsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission ||
        !provider.hasCreatePermission) {
      return null;
    }
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: _openCreateModal,
      tooltip: 'New Encashment Request',
      child: const Icon(Icons.add_rounded),
    );
  }

  List<Widget> _buildBody(MyEncashmentRequestsProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.myEncashmentRequests,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        _messageSliver(provider.utilsError ?? 'Failed to load filter data'),
      ];
    }

    return _buildList(provider);
  }

  void _openSummaryDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => Consumer<MyEncashmentRequestsProvider>(
        builder: (dialogContext, provider, _) => Dialog(
          elevation: 0,
          constraints: BoxConstraints(
            maxWidth: (MediaQuery.of(context).size.width * 0.9).clamp(300, 640),
          ),
          insetPadding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _buildSummary(
                provider,
                onViewOpenRequest: (id) {
                  Navigator.of(dialogContext).pop();
                  _openDetails(id);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(
    MyEncashmentRequestsProvider provider, {
    required void Function(int id) onViewOpenRequest,
  }) {
    final encashable = provider.encashable;
    switch (provider.summaryStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return Card(
          margin: EdgeInsets.zero,
          child: Container(
            padding: const EdgeInsets.all(16),
            child: const Column(
              spacing: 8,
              children: [
                SkeletonLoaderCard(height: 80, margin: EdgeInsets.zero),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: SkeletonLoaderCard(height: 80, margin: EdgeInsets.zero,),
                    ),
                    Expanded(
                      child: SkeletonLoaderCard(height: 80, margin: EdgeInsets.zero,),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: SkeletonLoaderCard(height: 80, margin: EdgeInsets.zero,),
                    ),
                    Expanded(
                      child: SkeletonLoaderCard(height: 80, margin: EdgeInsets.zero,),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case DataUiStatus.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            OutlinedErrorCard(
              icon: Icons.error_outline_rounded,
              title: 'Encashment Summary Unavailable',
              message:
                  provider.summaryError ?? 'Failed to load encashment summary',
              isExpanded: true,
            ),
            TextButton.icon(
              onPressed: provider.fetchSummary,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        );
      case DataUiStatus.loaded:
      case DataUiStatus.empty:
        if (encashable == null) return const SizedBox.shrink();
        final openRequestId = encashable.openRequestId;
        return EncashmentSummaryCard(
          encashable: encashable,
          onViewOpenRequest: openRequestId == null
              ? null
              : () => onViewOpenRequest(openRequestId),
        );
    }
  }

  List<Widget> _buildList(MyEncashmentRequestsProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          _messageSliver(
            provider.listError ?? 'Failed to load encashment requests',
          ),
        ];
      case DataUiStatus.empty:
        return [_emptySliver(provider.hasActiveFilters)];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final request = provider.items[index];
                return MyEncashmentListCard(
                  request: request,
                  onTap: () => _openDetails(request.id),
                );
              },
            ),
          ),
        ];
    }
  }

  SliverFillRemaining _emptySliver(bool filtered) {
    final textTheme = Theme.of(context).textTheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              filtered
                  ? Icons.search_off_rounded
                  : Icons.account_balance_wallet_outlined,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : 'No Encashment Requests',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'Try adjusting your filters.'
                  : 'You have not raised any encashment requests yet.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  SliverFillRemaining _messageSliver(String message) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<MyEncashmentRequestsProvider>(
          builder: (context, provider, child) {
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 2,
              onReset: provider.resetFilters,
              children: [
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
                EntityFilterDropdown<int>(
                  isDense: true,
                  label: 'Year',
                  icon: Icons.calendar_month_outlined,
                  width: width,
                  defaultValue: 'All Years',
                  items: provider.years,
                  displayText: (year) => year.toString(),
                  idOf: (year) => year,
                  selectedId: provider.selectedYear,
                  onChanged: (id) => provider.selectYear(id as int?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
