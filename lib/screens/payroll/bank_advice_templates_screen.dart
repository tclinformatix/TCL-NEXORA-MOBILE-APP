import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/bank_advice_templates_provider.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../applicationTemplates/utils/module_settings_widgets.dart';
import '../applicationTemplates/utils/template_list_card.dart';
import 'bank_advice_template_editor_screen.dart';

/// A company's bank advice layouts: one card each, a full-screen editor behind
/// Edit / New. Reached from the register's Templates icon (the web's
/// Templates button).
///
/// Cards rather than a paginated list: a company has a handful of layouts, not
/// thousands, and the card carries what actually tells one from another —
/// whether it is the default, whether it is active, and how its figures are
/// grouped. Gated on `payroll-settings`, as the endpoints are.
class BankAdviceTemplatesScreen extends StatelessWidget {
  const BankAdviceTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => BankAdviceTemplatesProvider(
        repository: context.read<BankAdviceRepository>(),
      ),
      child: const _TemplatesView(),
    );
  }
}

class _TemplatesView extends StatefulWidget {
  const _TemplatesView();

  @override
  State<_TemplatesView> createState() => _TemplatesViewState();
}

class _TemplatesViewState extends State<_TemplatesView> {
  final TextEditingController _companySearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<BankAdviceTemplatesProvider>();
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
    _companySearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BankAdviceTemplatesProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  /// Pushes the editor. The catalogue it needs is fetched first if the page's
  /// own attempt failed, so the editor never opens half-loaded.
  Future<void> _openEditor(BankAdviceTemplateModel? template) async {
    final provider = context.read<BankAdviceTemplatesProvider>();
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final catalogue = await provider.ensureCatalogue();
    if (catalogue == null || !mounted) return;

    // Untyped on purpose: a route built from the app's `routes` table is not a
    // `Route<bool?>`, so asking for one throws. The editor pops `true` once it
    // has saved something.
    final saved = await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.bankAdviceTemplateEditor,
      arguments: BankAdviceTemplateEditorArgs(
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
    final provider = context.watch<BankAdviceTemplatesProvider>();
    // The empty state carries its own button, so the FAB would only repeat it.
    final showFab =
        provider.hasCreatePermission &&
        provider.templatesStatus == DataUiStatus.loaded;

    return AppShell(
      currentRoute: AppRoutes.bankAdvice,
      endDrawer: _buildFilters(),
      floatingActionButton: showFab
          ? FloatingActionButton(
              onPressed: () => _openEditor(null),
              tooltip: 'New Template',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back to bank advices',
                  onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                title: 'Bank Advice Templates',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  if (provider.hasViewPermission)
                    IconButton(
                      tooltip: 'Bank Advice Template Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                ],
              ),
              ..._slivers(context, provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _slivers(
    BuildContext context,
    BankAdviceTemplatesProvider provider,
  ) {
    final permission = provider.permissionStatus;
    if (permission == DataUiStatus.initial ||
        permission == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        (provider.utilsStatus == DataUiStatus.initial &&
            provider.hasViewPermission)) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 3, itemHeight: 160),
        ),
      ];
    }
    if (permission == DataUiStatus.error) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ModuleSettingsErrorState(
            message: provider.permissionError ?? 'Failed to verify access',
            onRetry: _refresh,
          ),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.payrollSettings,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ModuleSettingsErrorState(
            message: provider.utilsError ?? 'Failed to load companies',
            onRetry: () => provider.fetchUtils(force: true),
          ),
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                provider.companies.isEmpty
                    ? 'No companies are available to configure.'
                    : 'No Company Selected.\nSelect a company from filters to see its bank advice templates.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ];
    }

    switch (provider.templatesStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const [
          SliverFillRemaining(
            child: GenericSkeletonLoader(itemCount: 3, itemHeight: 160),
          ),
        ];
      case DataUiStatus.error:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ModuleSettingsErrorState(
              message:
                  provider.templatesError ?? 'Failed to load the templates',
              onRetry: () => provider.fetchTemplates(),
            ),
          ),
        ];
      case DataUiStatus.empty:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(
              canCreate: provider.hasCreatePermission,
              onCreate: () => _openEditor(null),
            ),
          ),
        ];
      case DataUiStatus.loaded:
        final theme = Theme.of(context);
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            sliver: SliverList.list(
              children: [
                Text('Layouts', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'A layout decides how a salary advice letter reads and prints. '
                  'The default is used unless one is picked when the letter is raised.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final template in provider.templates)
                  _TemplateCard(
                    template: template,
                    busy: provider.busyTemplateId == template.id,
                    canUpdate: provider.hasUpdatePermission,
                    canCreate: provider.hasCreatePermission,
                    canDelete: provider.hasDeletePermission,
                    onOpen: () => _openEditor(template),
                  ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'A letter is printed from its layout each time it is '
                        'opened, so a layout that issued letters are rendered '
                        'from is deactivated rather than deleted — deleting it '
                        'would change how they reprint.',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ];
    }
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<BankAdviceTemplatesProvider>(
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

class _EmptyState extends StatelessWidget {
  final bool canCreate;
  final VoidCallback onCreate;

  const _EmptyState({required this.canCreate, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.mail_outline_rounded,
                size: 36,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No bank advice templates yet',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'A template decides how the salary advice letter reads — who it '
              'is addressed to, the sentence instructing the bank to debit '
              'your account, and which columns the employee schedule carries. '
              'Until one exists, advices print from the built-in layout.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (canCreate) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_circle_outline_rounded),
                label: const Text('New Template'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final BankAdviceTemplateModel template;
  final bool busy;
  final bool canUpdate;
  final bool canCreate;
  final bool canDelete;
  final VoidCallback onOpen;

  const _TemplateCard({
    required this.template,
    required this.busy,
    required this.canUpdate,
    required this.canCreate,
    required this.canDelete,
    required this.onOpen,
  });

  Future<void> _onAction(
    BuildContext context,
    TemplateCardAction action,
  ) async {
    final provider = context.read<BankAdviceTemplatesProvider>();
    switch (action) {
      case TemplateCardAction.samplePdf:
        await provider.openSamplePdf(template);
      case TemplateCardAction.makeDefault:
        await provider.setDefaultTemplate(template);
      case TemplateCardAction.duplicate:
        await provider.duplicateTemplate(template);
      case TemplateCardAction.delete:
        await showAppDialog<void>(
          context: context,
          builder: (dialogContext) => DeleteDialog(
            title: 'Delete Bank Advice Template',
            subtitle:
                'Delete this layout? A layout that issued letters are rendered '
                'from cannot be deleted — deactivate it instead.',
            content: Text(
              template.name,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            isIrreversible: true,
            onDelete: () async {
              Navigator.pop(dialogContext);
              await provider.deleteTemplate(template);
            },
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TemplateListCard(
      name: template.name,
      description: template.description,
      blockCount: template.blockCount,
      accentColor: template.accentColor,
      isDefault: template.isDefault,
      isActive: template.isActive,
      busy: busy,
      canUpdate: canUpdate,
      canCreate: canCreate,
      canDelete: canDelete,
      onOpen: onOpen,
      onAction: (action) => _onAction(context, action),
      extraChips: [
        OutlinedChip(
          label: BankAdviceNumberFormat.labelOf(template.numberFormat),
          color: Colors.blueGrey,
        ),
      ],
    );
  }
}
