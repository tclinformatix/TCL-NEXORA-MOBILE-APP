import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_scope_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import 'utils/role_utils.dart';

/// Which companies and locations the role's records are visible for. Separate
/// from what can be done with them (the permissions tab).
class RoleScopeTab extends StatefulWidget {
  final Future<void> Function() onChanged;

  const RoleScopeTab({super.key, required this.onChanged});

  @override
  State<RoleScopeTab> createState() => _RoleScopeTabState();
}

class _RoleScopeTabState extends State<RoleScopeTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<RoleScopeProvider>().search,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<RoleScopeProvider>();
      if (provider.status == DataUiStatus.initial) provider.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmApply(RoleScopeProvider provider) async {
    String describe(int companies, int locations) =>
        '${counted(companies, 'company', 'companies')}, '
        '${counted(locations, 'location')}';
    final addCompanies = provider.companiesToAdd.length;
    final addLocations = provider.locationsToAdd.length;
    final removeCompanies = provider.companiesToRemove.length;
    final removeLocations = provider.locationsToRemove.length;

    final confirmed = await showDialog<bool>(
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
    final provider = context.watch<RoleScopeProvider>();
    final details = context.watch<RoleDetailsProvider>();
    final role = details.role;
    // The server refuses scope changes on system and inactive roles.
    final locked = role == null || role.isSystemRole || !role.isActive;
    final canAdd = !locked && details.canAddScope;
    final canRemove = !locked && details.canRemoveScope;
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
            child: _body(context, provider, canAdd, canRemove, locked),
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

  Widget _body(
    BuildContext context,
    RoleScopeProvider provider,
    bool canAdd,
    bool canRemove,
    bool locked,
  ) {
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
      required VoidCallback onToggle,
    }) {
      // Unticking what is saved needs the remove permission, ticking something
      // new needs the assign one.
      final enabled = wasSelected ? canRemove : canAdd;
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
      if (locked)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: RoleNotice.text(
            color: roleWarningColor,
            icon: Icons.lock_outline_rounded,
            message:
                'The data scope of a system or inactive role cannot be '
                'changed.',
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
          subtitle: location.companyName,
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
