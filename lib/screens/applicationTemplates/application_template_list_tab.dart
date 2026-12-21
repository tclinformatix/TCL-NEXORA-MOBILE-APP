import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../providers/applicationTemplateProviders/module_settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/module_settings_widgets.dart';
import 'utils/template_list_card.dart';

/// The Application Templates tab: the company's templates for one module, one
/// card each.
///
/// Cards rather than a paginated list: the endpoint returns a plain array
/// because a company has a handful of these, not thousands, and the card
/// carries what actually tells one template from another — whether it is the
/// default, whether it is active, and how many blocks it has.
class ApplicationTemplateListTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  /// Opens the editor on [template], or on a new one when null.
  final void Function(ApplicationTemplateModel? template) onOpenEditor;

  const ApplicationTemplateListTab({
    super.key,
    required this.onRefresh,
    required this.onOpenEditor,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ModuleSettingsProvider>();
    // The empty state carries its own button, so the FAB would only repeat it.
    final showFab =
        provider.hasCreatePermission &&
        provider.templatesStatus == DataUiStatus.loaded;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: showFab
          ? FloatingActionButton(
              onPressed: () => onOpenEditor(null),
              tooltip: 'New Template',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: _slivers(context, provider),
        ),
      ),
    );
  }

  List<Widget> _slivers(BuildContext context, ModuleSettingsProvider provider) {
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
              module: provider.module,
              canCreate: provider.hasCreatePermission,
              onCreate: () => onOpenEditor(null),
            ),
          ),
        ];
      case DataUiStatus.loaded:
        final enforce =
            provider.settings?.flag('enforce_default_template') ?? false;
        final theme = Theme.of(context);
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            sliver: SliverList.list(
              children: [
                Text(
                  'Application Templates',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  enforce
                      ? 'Enforced — every download uses the default template.'
                      : 'Users may pick any active template when downloading.',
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
                    onOpen: () => onOpenEditor(template),
                  ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'The Download Application button on a ${provider.module.nounLower} '
                        'uses the default template${enforce ? '' : ', unless the user picks another'}.',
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
}

class _EmptyState extends StatelessWidget {
  final ApplicationTemplateModuleConfig module;
  final bool canCreate;
  final VoidCallback onCreate;

  const _EmptyState({
    required this.module,
    required this.canCreate,
    required this.onCreate,
  });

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
                Icons.description_outlined,
                size: 36,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No application templates yet',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'A template decides how a ${module.nounLower} application prints — '
              'the request details, the applicant’s reason and the approval '
              'signatures. Until one exists, downloads fall back to the built-in layout.',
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
  final ApplicationTemplateModel template;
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
    final provider = context.read<ModuleSettingsProvider>();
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
            title: 'Delete Application Template',
            subtitle:
                'Delete this ${provider.module.nounLower} application template? '
                'Documents already downloaded keep their layout.',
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
    );
  }
}
