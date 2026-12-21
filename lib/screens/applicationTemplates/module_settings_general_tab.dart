import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/applicationTemplateProviders/module_settings_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/module_settings_widgets.dart';

/// The General tab: the document rules for one module, for the selected
/// company.
///
/// Deliberately says nothing about approvals. Who signs a loan or an advance is
/// owned by the signatory engine and configured there; a second set of switches
/// here would give a company two places claiming to control the same chain.
///
/// An unconfigured company gets the model defaults back from the read endpoint,
/// so the tab never has a meaningless empty state — what it shows is what the
/// system is already doing.
class ModuleSettingsGeneralTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const ModuleSettingsGeneralTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ModuleSettingsProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider),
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
    final status = provider.settingsStatus;
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 3, itemHeight: 140),
        ),
      ];
    }
    final settings = provider.settings;
    if (status == DataUiStatus.error || settings == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ModuleSettingsErrorState(
            message: provider.settingsError ?? 'Failed to load settings',
            onRetry: () => provider.fetchSettings(),
          ),
        ),
      ];
    }

    final module = provider.module;
    final theme = Theme.of(context);
    final canEdit = provider.canEditSettings;

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        sliver: SliverList.list(
          children: [
            Text(
              'Application Document Rules',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              'How a ${module.nounLower} application prints for this company. '
              'Approval routing is configured in the signatory engine, not here.',
              style: theme.textTheme.bodySmall,
            ),
            if (!settings.configured) ...[
              const SizedBox(height: 8),
              const OutlinedInfoCard(
                icon: Icons.info_outline_rounded,
                isExpanded: true,
                color: Colors.teal,
                message:
                    'This company has never been configured — the values below are the defaults already in effect. Saving records them explicitly.',
              ),
            ],
            const SizedBox(height: 8),
            for (final toggle in module.toggles)
              _ToggleCard(
                toggle: toggle,
                value: provider.formFlag(toggle.key),
                enabled: canEdit && !provider.savingSettings,
                onChanged: (value) => provider.setFlag(toggle.key, value),
              ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: provider.isSettingsDirty && !provider.savingSettings
                    ? provider.saveSettings
                    : null,
                icon: provider.savingSettings
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: const Text('Save Changes'),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget? _buildFab(BuildContext context, ModuleSettingsProvider provider) {
    final settings = provider.settings;
    if (provider.settingsStatus != DataUiStatus.loaded || settings == null) {
      return null;
    }
    final saved = settings.id != null;

    final actions = <ActionButton>[
      if (saved && provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmReset(context, provider),
          icon: Icons.restart_alt_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Reset to Defaults',
        ),
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: () => _openModelHistory(context, provider),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
    ];
    if (actions.isEmpty) return null;
    return ExpandableFab(children: actions);
  }

  void _confirmReset(BuildContext context, ModuleSettingsProvider provider) {
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Reset ${provider.module.noun} Settings',
        subtitle:
            'This puts the company back on the default ${provider.module.nounLower} settings.',
        content: Text(
          provider.selectedCompany?.name ?? '',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: false,
        onDelete: () async {
          Navigator.pop(dialogContext);
          await provider.resetSettings();
        },
      ),
    );
  }

  void _openModelHistory(
    BuildContext context,
    ModuleSettingsProvider provider,
  ) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AuditHistoryModal(
        baseEndpoint: ApiEndpoints.moduleSettingsModelHistory(
          provider.module.settingsBaseUrl,
        ),
        fallbackModelName: provider.module.title,
        backend: BackendSource.hrm,
      ),
    );
  }
}

class _ToggleCard extends StatelessWidget {
  final ModuleSettingToggle toggle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ToggleCard({
    required this.toggle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(toggle.icon, color: AppTheme.primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    toggle.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Switch.adaptive(value: value, onChanged: enabled ? onChanged : null),
              ],
            ),
            const SizedBox(height: 8),
            Text(toggle.help, style: theme.textTheme.bodySmall),
            // Shown only while the switch is on, and only where turning it on
            // changes more than a document.
            if (toggle.warning != null && value)
              OutlinedInfoCard(
                icon: Icons.warning_amber_rounded,
                color: Colors.orange,
                isExpanded: true,
                message: toggle.warning,
              ),
          ],
        ),
      ),
    );
  }
}
