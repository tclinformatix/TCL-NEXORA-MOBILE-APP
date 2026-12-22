import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/permissionProviders/default_permissions_provider.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import 'utils/role_utils.dart';

/// The active employees who do not hold the default permissions.
class DefaultCoverageTab extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final VoidCallback onApply;

  const DefaultCoverageTab({
    super.key,
    required this.onRefresh,
    required this.onApply,
  });

  @override
  State<DefaultCoverageTab> createState() => _DefaultCoverageTabState();
}

class _DefaultCoverageTabState extends State<DefaultCoverageTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<DefaultPermissionsProvider>().search,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final page = context.watch<DefaultPermissionsProvider>();
    final coverage = page.coverage;
    if (coverage == null) return const SizedBox.shrink();
    final missing = coverage.missing;

    return Column(
      children: [
        if (missing > 0) ...[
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
                        page.setSearch('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
              onChanged: (v) => page.setSearch(v ?? ''),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    '${counted(missing, 'employee')} without them',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                if (page.canApply)
                  TextButton(
                    onPressed: page.isApplying ? null : widget.onApply,
                    child: Text('Apply to all $missing'),
                  ),
              ],
            ),
          ),
        ],
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: _list(context, page),
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, DefaultPermissionsProvider page) {
    Widget fill(Widget child) => CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );

    final coverage = page.coverage!;
    if (coverage.missing == 0) {
      return fill(
        const RoleMessageView(
          icon: Icons.check_circle_outline_rounded,
          message: 'Every active employee holds the default permissions.',
        ),
      );
    }
    final employees = page.visibleMissing;
    if (employees.isEmpty) {
      return fill(const RoleMessageView(message: 'No employees found.'));
    }

    final theme = Theme.of(context);
    final listed = coverage.missingEmployees.length;
    final truncated = coverage.missing > listed;

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: employees.length + (truncated ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == employees.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Only the first $listed of ${coverage.missing} are listed.',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium,
            ),
          );
        }
        final employee = employees[index];
        return ListTile(
          key: ValueKey(employee.id),
          dense: true,
          title: Text(employee.name, style: theme.textTheme.bodySmall),
          subtitle: Text(
            [
              'ID: ${employee.employeeId}',
              if (employee.department.isNotEmpty) employee.department,
              if (employee.company.isNotEmpty) employee.company,
            ].join(' · '),
            style: theme.textTheme.labelMedium,
          ),
        );
      },
    );
  }
}
