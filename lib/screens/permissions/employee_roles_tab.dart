import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permissions/role_models.dart';
import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../providers/permissionProviders/employee_roles_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import 'utils/role_utils.dart';

/// The roles the person holds: held ones first, tick to add, untick to remove.
class EmployeeRolesTab extends StatefulWidget {
  final Future<void> Function() onChanged;

  const EmployeeRolesTab({super.key, required this.onChanged});

  @override
  State<EmployeeRolesTab> createState() => _EmployeeRolesTabState();
}

class _EmployeeRolesTabState extends State<EmployeeRolesTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<EmployeeRolesProvider>().search,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<EmployeeRolesProvider>();
      if (provider.status == DataUiStatus.initial) provider.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmApply(EmployeeRolesProvider provider) async {
    final toAdd = provider.toAdd;
    final toRemove = provider.toRemove;
    final name =
        context.read<EmployeeAccessDetailsProvider>().employee?.name ??
        'this employee';

    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        List<Widget> list(String title, Color color, List<RoleModel> roles) =>
            roles.isEmpty
            ? const []
            : [
                const SizedBox(height: 12),
                Text(
                  '$title (${roles.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final role in roles)
                  Text(role.name, style: theme.textTheme.labelLarge),
              ];

        return AlertDialog(
          title: Text('Update roles for $name?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...list('Roles to add', roleSuccessColor, toAdd),
                ...list('Roles to remove', AppTheme.dangerColor, toRemove),
              ],
            ),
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
        );
      },
    );
    if (confirmed != true) return;
    if (await provider.apply() && mounted) await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<EmployeeRolesProvider>();
    final canAssign = context
        .watch<EmployeeAccessDetailsProvider>()
        .canAssignRoles;
    final changes = provider.changeCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: CustomTextFormField(
            controller: _search,
            hint: 'Search roles…',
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
        if (provider.status == DataUiStatus.loaded)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${counted(provider.heldCount, 'role')} held. Roles are the '
                'normal way to grant access; use direct overrides for '
                'exceptions.',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.load,
            child: _list(context, provider, canAssign),
          ),
        ),
        if (changes > 0 && canAssign)
          RoleStagedChangesBar(
            summary: counted(changes, 'unsaved change'),
            busy: provider.isSubmitting,
            onDiscard: provider.discard,
            onApply: () => _confirmApply(provider),
          ),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    EmployeeRolesProvider provider,
    bool canAssign,
  ) {
    Widget fill(Widget child) => CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );

    switch (provider.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return fill(const Center(child: CircularProgressIndicator()));
      case DataUiStatus.error:
        return fill(
          RoleMessageView(
            message: provider.error ?? 'Failed to load roles',
            onAction: provider.load,
          ),
        );
      case DataUiStatus.empty:
        return fill(
          const RoleMessageView(message: 'No active roles available.'),
        );
      case DataUiStatus.loaded:
        final roles = provider.visible;
        if (roles.isEmpty) {
          return fill(const RoleMessageView(message: 'No roles found.'));
        }
        final theme = Theme.of(context);
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: roles.length,
          itemBuilder: (context, index) {
            final role = roles[index];
            return CheckboxListTile(
              key: ValueKey(role.id),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: provider.isSelected(role.id),
              onChanged: canAssign ? (_) => provider.toggle(role.id) : null,
              title: Text(role.name, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
              subtitle: Text(
                [
                  counted(role.permissionsCount, 'permission'),
                  if (role.description.trim().isNotEmpty) role.description,
                ].join(' · '),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge,
              ),
            );
          },
        );
    }
  }
}
