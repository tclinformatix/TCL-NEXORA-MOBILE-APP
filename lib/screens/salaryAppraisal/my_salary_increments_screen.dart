import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/salaryAppraisalProviders/my_salary_increments_provider.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../routes/app_routes.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../app_shell.dart';
import 'modals/salary_increment_form_modal.dart';
import 'utils/salary_increment_utils.dart';
import 'utils/salary_increment_widgets.dart';
import '../../routes/app_navigation.dart';

/// My Salary Increment Requests (`employee-salary-increment-request`): the
/// signed-in employee's own requests, paginated and filtered by status, with a
/// create action (a draft) that opens straight into the details page, where it
/// is submitted.
///
/// The counterpart of `SalaryIncrementManagementScreen`, which shares its card,
/// its form and its details page. There is no search field (the employee's list
/// is short and the backend has no search for it), so the filter icon sits in
/// the app bar.
class MySalaryIncrementsScreen extends StatefulWidget {
  const MySalaryIncrementsScreen({super.key});

  @override
  State<MySalaryIncrementsScreen> createState() =>
      _MySalaryIncrementsScreenState();
}

class _MySalaryIncrementsScreenState extends State<MySalaryIncrementsScreen> {
  final _jumpController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MySalaryIncrementsProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        setState(() {});
      }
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
    final provider = context.read<MySalaryIncrementsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openDetails(int requestId, {int? companyId}) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.mySalaryIncrementDetails,
      arguments: SalaryIncrementDetailsArgs(
        requestId: requestId,
        companyId: companyId,
      ),
    );
  }

  Future<void> _openCreateModal(MySalaryIncrementsProvider provider) async {
    final repository = context.read<MySalaryIncrementRepository>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryIncrementFormModal(
        repository: repository,
        pickEmployee: false,
        companies: provider.companies,
        defaultCompanyId: provider.defaultCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    final createdId = await provider.createRequest(result);
    if (createdId == null || !mounted) return;
    _openDetails(createdId, companyId: provider.defaultCompanyId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MySalaryIncrementsProvider>();
    return AppShell(
      currentRoute: AppRoutes.mySalaryIncrements,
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
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('my_salary_increments'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'My Salary Increment Requests',
                // No search field, so the filter has nowhere else to sit.
                actions: [
                  if (provider.hasViewPermission)
                    IconButton(
                      tooltip: 'Salary Increment Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: Badge(
                        isLabelVisible: provider.activeFilterCount > 0,
                        label: Text('${provider.activeFilterCount}'),
                        child: const Icon(Icons.filter_alt_rounded),
                      ),
                    ),
                ],
              ),
              ..._buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildFab(MySalaryIncrementsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission ||
        !provider.hasCreatePermission) {
      return null;
    }
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: () => _openCreateModal(provider),
      tooltip: 'New Salary Increment Request',
      child: const Icon(Icons.add_rounded),
    );
  }

  List<Widget> _buildBody(MySalaryIncrementsProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [_skeletonSliver];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employeeSalaryIncrementRequest,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const [_skeletonSliver];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        SalaryIncrementMessageSliver(
          message: provider.utilsError ?? 'Failed to load filter data',
        ),
      ];
    }
    return _buildList(provider);
  }

  static const _skeletonSliver = SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
  );

  List<Widget> _buildList(MySalaryIncrementsProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 140),
              SkeletonLoaderCard(height: 140),
              SkeletonLoaderCard(height: 140),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          SalaryIncrementMessageSliver(
            message:
                provider.listError ??
                'Failed to load your salary increment requests',
          ),
        ];
      case DataUiStatus.empty:
        return [
          SalaryIncrementEmptySliver(
            filtered: provider.selectedStatus != null,
            emptyMessage: 'You have not raised any salary increment request.',
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: () => _openCreateModal(provider),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New Salary Increment Request'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final request = provider.items[index];
                return SalaryIncrementListCard(
                  request: request,
                  statuses: provider.statuses,
                  onTap: () => _openDetails(
                    request.id,
                    companyId: provider.defaultCompanyId,
                  ),
                );
              },
            ),
          ),
        ];
    }
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 320.0 : constraints.maxWidth;
        return Consumer<MySalaryIncrementsProvider>(
          builder: (context, provider, child) {
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              onReset: provider.resetFilters,
              children: [
                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses,
                  displayText: (status) => status.label,
                  idOf: (status) => status.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as String?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
