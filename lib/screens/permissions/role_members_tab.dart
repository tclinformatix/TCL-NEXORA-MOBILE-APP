import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permissions/role_access_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_members_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import 'utils/role_utils.dart';

/// Who holds the role: current members first, tick to add, untick to remove.
class RoleMembersTab extends StatefulWidget {
  final Future<void> Function() onChanged;

  const RoleMembersTab({super.key, required this.onChanged});

  @override
  State<RoleMembersTab> createState() => _RoleMembersTabState();
}

class _RoleMembersTabState extends State<RoleMembersTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<RoleMembersProvider>().search,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<RoleMembersProvider>();
      if (provider.status == DataUiStatus.initial) provider.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmApply(RoleMembersProvider provider) async {
    final toAdd = provider.toAdd;
    final toRemove = provider.toRemove;
    final roleName =
        context.read<RoleDetailsProvider>().role?.name ?? 'this role';

    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        List<Widget> list(
          String title,
          Color color,
          List<DirectoryEmployee> people,
        ) => people.isEmpty
            ? const []
            : [
                const SizedBox(height: 12),
                Text(
                  '$title (${people.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final person in people.take(15))
                  Text(person.name, style: theme.textTheme.labelLarge),
                if (people.length > 15)
                  Text(
                    '+${people.length - 15} more',
                    style: theme.textTheme.labelMedium,
                  ),
              ];

        return AlertDialog(
          title: Text('Update membership of "$roleName"?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...list('To add', roleSuccessColor, toAdd),
                ...list('To remove', AppTheme.dangerColor, toRemove),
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

    final failures = await provider.apply();
    if (!mounted) return;
    await widget.onChanged();
    if (!mounted || failures == null || failures.isEmpty) return;
    await _showFailures(failures);
  }

  Future<void> _showFailures(List<MembershipFailure> failures) =>
      showAppDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Some employees were not updated'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                for (final failure in failures)
                  Text('${failure.userId} — ${failure.error}'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<RoleMembersProvider>();
    final details = context.watch<RoleDetailsProvider>();
    final canAssign = details.canAssignMembers;
    final changes = provider.changeCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: CustomTextFormField(
            controller: _search,
            hint: 'Search by name, ID or department…',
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
          _controls(context, provider, canAssign),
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

  Widget _controls(
    BuildContext context,
    RoleMembersProvider provider,
    bool canAssign,
  ) {
    final theme = Theme.of(context);
    Widget segment(String label) => Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.brightness == Brightness.dark ? Colors.white : null,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<bool>(
              groupValue: provider.membersOnly,
              children: {
                false: segment('Everyone'),
                true: segment('Members (${provider.memberCount})'),
              },
              onValueChanged: (value) {
                if (value != null) provider.setMembersOnly(value);
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${provider.selectedCount} selected',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (canAssign)
                TextButton(
                  onPressed: provider.toggleAllVisible,
                  child: Text(
                    provider.allVisibleSelected ? 'Deselect All' : 'Select All',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    RoleMembersProvider provider,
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
            message: provider.error ?? 'Failed to load members',
            onAction: provider.load,
          ),
        );
      case DataUiStatus.empty:
        return fill(const RoleMessageView(message: 'No employees found.'));
      case DataUiStatus.loaded:
        final employees = provider.visible;
        if (employees.isEmpty) {
          return fill(
            RoleMessageView(
              message: provider.membersOnly && provider.search.isEmpty
                  ? 'Nobody you can see holds this role.'
                  : 'No employees found.',
            ),
          );
        }
        final theme = Theme.of(context);
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: employees.length,
          itemBuilder: (context, index) {
            final employee = employees[index];
            final selected = provider.isSelected(employee.id);
            // Without a login there is nobody to give the role to.
            final enabled = canAssign && (employee.hasLogin || selected);
            return CheckboxListTile(
              key: ValueKey(employee.id),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: selected,
              onChanged: enabled ? (_) => provider.toggle(employee) : null,
              title: Text(employee.name, style: theme.textTheme.bodySmall),
              subtitle: Text(
                [
                  'ID: ${employee.employeeId}',
                  if (employee.department.isNotEmpty)
                    employee.department
                  else if (employee.designation.isNotEmpty)
                    employee.designation,
                  if (!employee.hasLogin) 'No login',
                ].join(' · '),
                style: theme.textTheme.labelMedium,
              ),
            );
          },
        );
    }
  }
}
