import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/permission_models.dart';
import '../../providers/applicationTemplateProviders/module_settings_provider.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'application_template_editor_screen.dart';
import 'application_template_list_tab.dart';
import 'module_settings_general_tab.dart';
import 'utils/module_settings_widgets.dart';

/// The settings screen shared by Loan, Salary Advance and Early Payout: the
/// per-company document rules (General) and the company's application
/// templates, behind one company filter.
///
/// The three features differ only in [module], so each is a few lines that hand
/// this screen its [ApplicationTemplateModuleConfig] and route — the same shape
/// as `ReportCatalogueScreen`. The provider is page-scoped for the same reason:
/// the permission feature and endpoints are supplied per instance.
class ModuleSettingsScreen extends StatelessWidget {
  final ApplicationTemplateModuleConfig module;
  final String currentRoute;

  const ModuleSettingsScreen({
    super.key,
    required this.module,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ModuleSettingsProvider(
        repository: context.read<ApplicationTemplateRepository>(),
        module: module,
      ),
      child: _ModuleSettingsView(currentRoute: currentRoute),
    );
  }
}

class _ModuleSettingsView extends StatefulWidget {
  final String currentRoute;

  const _ModuleSettingsView({required this.currentRoute});

  @override
  State<_ModuleSettingsView> createState() => _ModuleSettingsViewState();
}

class _ModuleSettingsViewState extends State<_ModuleSettingsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );
  final TextEditingController _companySearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<ModuleSettingsProvider>();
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
    _tabController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<ModuleSettingsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  /// Pushes the editor. The catalogue it needs is fetched first if the page's
  /// own attempt failed, so the editor never opens half-loaded.
  Future<void> _openEditor(ApplicationTemplateModel? template) async {
    final provider = context.read<ModuleSettingsProvider>();
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final catalogue = await provider.ensureCatalogue();
    if (catalogue == null || !mounted) return;

    // Untyped on purpose: a route built from the app's `routes` table is not a
    // `Route<bool?>`, so asking for one throws. The editor pops `true` once it
    // has saved something.
    final saved = await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.applicationTemplateEditor,
      arguments: ApplicationTemplateEditorArgs(
        module: provider.module,
        companyId: companyId,
        template: template,
        catalogue: catalogue,
        canSave: template == null
            ? provider.hasCreatePermission
            : provider.hasUpdatePermission,
      ),
    );
    if (saved == true && mounted) {
      await provider.fetchTemplates(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ModuleSettingsProvider>();

    return AppShell(
      currentRoute: widget.currentRoute,
      endDrawer: _buildFilters(),
      child: Builder(
        builder: (context) {
          final message = _gateSliver(provider);
          if (message != null) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: provider.module.title,
                  ),
                  message,
                ],
              ),
            );
          }

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: provider.module.title,
                subtitle: provider.selectedCompany?.name,
                actions: [
                  IconButton(
                    tooltip: '${provider.module.title} Filters',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    icon: const Icon(Icons.filter_alt_rounded),
                  ),
                ],
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: const [
                      TabHeader(
                        title: 'General',
                        icon: Icons.settings_outlined,
                      ),
                      TabHeader(
                        title: 'Application Templates',
                        icon: Icons.description_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                ModuleSettingsGeneralTab(onRefresh: _refresh),
                ApplicationTemplateListTab(
                  onRefresh: _refresh,
                  onOpenEditor: _openEditor,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// The sliver to show instead of the tabs, or null when the tabs can show.
  Widget? _gateSliver(ModuleSettingsProvider provider) {
    final permission = provider.permissionStatus;
    final checkingAccess =
        permission == DataUiStatus.initial ||
        permission == DataUiStatus.loading;
    // Between the permission check and the companies request there is a frame
    // with nothing loaded yet; it is still loading, not empty.
    final loadingCompanies =
        provider.utilsStatus == DataUiStatus.loading ||
        (provider.utilsStatus == DataUiStatus.initial &&
            provider.hasViewPermission);
    if (checkingAccess || loadingCompanies) {
      return const SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 3, itemHeight: 160),
      );
    }
    if (permission == DataUiStatus.error) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: ModuleSettingsErrorState(
          message: provider.permissionError ?? 'Failed to verify access',
          onRetry: _refresh,
        ),
      );
    }
    if (!provider.hasViewPermission) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            provider.module.permissionFeature,
            PermissionAction.view,
          ),
        ),
      );
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: ModuleSettingsErrorState(
          message: provider.utilsError ?? 'Failed to load companies',
          onRetry: () => provider.fetchUtils(force: true),
        ),
      );
    }
    if (provider.selectedCompany == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              provider.companies.isEmpty
                  ? 'No companies are available to configure.'
                  : 'No Company Selected.\nSelect a company from filters to configure its ${provider.module.nounLower} settings.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return null;
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<ModuleSettingsProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              children: [
                CompanyFilterDropdown<ModuleSettingsCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}
