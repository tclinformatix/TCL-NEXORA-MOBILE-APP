import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../providers/permissionProviders/permission_scope_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../utils/role_utils.dart';

/// Which companies and locations records are visible for. Separate from what
/// can be done with them (the permissions).
class PermissionScopeTab<P extends PermissionScopeProvider>
    extends StatefulWidget {
  /// Ticking something new, and unticking something saved.
  final bool canAdd;
  final bool canRemove;

  /// Why nothing can be changed, when that is so.
  final String? lockedMessage;
  final Future<void> Function() onChanged;

  const PermissionScopeTab({
    super.key,
    required this.canAdd,
    required this.canRemove,
    required this.onChanged,
    this.lockedMessage,
  });

  @override
  State<PermissionScopeTab<P>> createState() => _PermissionScopeTabState<P>();
}

class _PermissionScopeTabState<P extends PermissionScopeProvider>
    extends State<PermissionScopeTab<P>>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<P>().search,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<P>();
      if (provider.status == DataUiStatus.initial) provider.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmApply(P provider) async {
    String describe(int companies, int locations) =>
        '${counted(companies, 'company', 'companies')}, '
        '${counted(locations, 'location')}';
    final addCompanies = provider.companiesToAdd.length;
    final addLocations = provider.locationsToAdd.length;
    final removeCompanies = provider.companiesToRemove.length;
    final removeLocations = provider.locationsToRemove.length;

    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update data scope?'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (addCompanies + addLocations > 0)
              Text(
                'New access to grant: ${describe(addCompanies, addLocations)}',
                style: const TextStyle(color: roleSuccessColor),
              ),
            if (removeCompanies + removeLocations > 0)
              Text(
                'Access to revoke: '
                '${describe(removeCompanies, removeLocations)}',
                style: const TextStyle(color: AppTheme.dangerColor),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apply changes'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await provider.apply();
    if (mounted) await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<P>();
    final changes = provider.changeCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: CustomTextFormField(
            controller: _search,
            hint: 'Search companies and locations…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffix: _search.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear',
                    onPressed: () {
                      _search.clear();
                      provider.setSearch('');
                    },
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
            onChanged: (v) => provider.setSearch(v ?? ''),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.load,
            child: _body(context, provider),
          ),
        ),
        if (changes > 0)
          RoleStagedChangesBar(
            summary: counted(changes, 'unsaved change'),
            busy: provider.isSubmitting,
            onDiscard: provider.discard,
            onApply: () => _confirmApply(provider),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, P provider) {
    Widget fill(Widget child) => CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );

    if (provider.status == DataUiStatus.error) {
      return fill(
        RoleMessageView(
          message: provider.error ?? 'Failed to load data scope',
          onAction: provider.load,
        ),
      );
    }
    if (provider.status != DataUiStatus.loaded) {
      return fill(const Center(child: CircularProgressIndicator()));
    }

    final theme = Theme.of(context);
    final companies = provider.visibleCompanies;
    final locations = provider.visibleLocations;

    Widget heading(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
    Widget note(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text, style: theme.textTheme.labelLarge),
    );
    Widget tile({
      required Key key,
      required bool selected,
      required bool wasSelected,
      required String title,
      String? subtitle,
      bool kept = false,
      required VoidCallback onToggle,
    }) {
      // Unticking what is saved needs the remove permission, ticking something
      // new needs the assign one. [kept] entries stay once saved.
      final enabled = wasSelected ? widget.canRemove && !kept : widget.canAdd;
      return CheckboxListTile(
        key: key,
        dense: true,
        controlAffinity: ListTileControlAffinity.leading,
        value: selected,
        onChanged: enabled ? (_) => onToggle() : null,
        title: Text(title, style: theme.textTheme.bodySmall),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: theme.textTheme.labelMedium),
      );
    }

    final rows = <Widget>[
      note(
        'Which companies and locations the records are visible for. This is '
        'separate from what actions can be performed.',
      ),
      if (widget.lockedMessage != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: RoleNotice.text(
            color: roleWarningColor,
            icon: Icons.lock_outline_rounded,
            message: widget.lockedMessage!,
          ),
        ),
      heading('Companies (${provider.selectedCompanyCount} selected)'),
      if (companies.isEmpty) note('No companies found.'),
      for (final company in companies)
        tile(
          key: ValueKey('company-${company.id}'),
          selected: provider.isCompanySelected(company.id),
          wasSelected: provider.wasCompanySelected(company.id),
          title: company.name,
          subtitle: provider.protectedCompanyIds.contains(company.id)
              ? 'Working company'
              : null,
          kept: provider.protectedCompanyIds.contains(company.id),
          onToggle: () => provider.toggleCompany(company.id),
        ),
      heading('Locations (${provider.selectedLocationCount} selected)'),
      if (locations.isEmpty)
        note(
          provider.selectedCompanyCount == 0
              ? 'Select at least one company to see its locations.'
              : 'No locations found for the selected companies.',
        ),
      for (final location in locations)
        tile(
          key: ValueKey('location-${location.id}'),
          selected: provider.isLocationSelected(location.id),
          wasSelected: provider.wasLocationSelected(location.id),
          title: location.name,
          subtitle: provider.protectedLocationIds.contains(location.id)
              ? '${location.companyName} · Working location'
              : location.companyName,
          kept: provider.protectedLocationIds.contains(location.id),
          onToggle: () => provider.toggleLocation(location.id),
        ),
    ];

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index],
    );
  }
}
