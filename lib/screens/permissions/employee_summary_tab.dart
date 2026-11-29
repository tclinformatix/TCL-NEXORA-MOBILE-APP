import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permissions/employee_access_models.dart';
import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import 'utils/role_utils.dart';

Color _sourceColor(AccessSource source) => switch (source) {
  AccessSource.role => Colors.blue,
  AccessSource.directGrant => roleSuccessColor,
  AccessSource.directDeny => AppTheme.dangerColor,
};

/// What this person can actually do, and where each permission comes from,
/// under a search field (with its source filter) that stays put.
class EmployeeSummaryTab extends StatefulWidget {
  final VoidCallback onHistory;

  const EmployeeSummaryTab({super.key, required this.onHistory});

  @override
  State<EmployeeSummaryTab> createState() => _EmployeeSummaryTabState();
}

class _EmployeeSummaryTabState extends State<EmployeeSummaryTab>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _search = TextEditingController();
  EffectiveFilter _filter = EffectiveFilter.all;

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
    final details = context.watch<EmployeeAccessDetailsProvider>();
    final effective = details.effective;
    final hasAny = effective != null && effective.permissions.isNotEmpty;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: details.canViewHistory
          ? FloatingActionButton(
              heroTag: 'employee_summary_fab',
              onPressed: widget.onHistory,
              tooltip: 'View Access History',
              child: const Icon(Icons.history_rounded),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (hasAny)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _search,
                  hint: 'Search feature or action…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _sourceMenu(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: details.reload,
                child: ListView(
                  // Pull to refresh works even when the list does not fill.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  children: _access(context, details),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Which sources to list; the badge shows that some are left out.
  Widget _sourceMenu() => PopupMenuButton<EffectiveFilter>(
    tooltip: 'Filter by source',
    position: PopupMenuPosition.under,
    onSelected: (filter) => setState(() => _filter = filter),
    itemBuilder: (_) => [
      for (final filter in EffectiveFilter.values)
        CheckedPopupMenuItem(
          value: filter,
          checked: filter == _filter,
          child: Text(filter.label),
        ),
    ],
    icon: Badge(
      isLabelVisible: _filter != EffectiveFilter.all,
      child: const Icon(Icons.filter_alt_rounded),
    ),
  );

  List<Widget> _access(
    BuildContext context,
    EmployeeAccessDetailsProvider details,
  ) {
    final theme = Theme.of(context);
    final effective = details.effective;
    if (effective == null) {
      return [
        if (details.effectiveStatus == DataUiStatus.error)
          RoleMessageView(
            message: details.effectiveError ?? 'Failed to load their access',
            onAction: details.fetchEffective,
          )
        else
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
      ];
    }
    if (effective.permissions.isEmpty) {
      return const [
        RoleMessageView(
          icon: Icons.lock_outline_rounded,
          message:
              'No access at all. Assign a role or grant permissions directly.',
        ),
      ];
    }

    final modules = effective.modules(query: _search.text, filter: _filter);
    final narrowed =
        _search.text.trim().isNotEmpty || _filter != EffectiveFilter.all;

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Tap a permission for its source.',
              style: theme.textTheme.labelLarge,
            ),
            for (final source in AccessSource.values)
              OutlinedChip(label: source.label, color: _sourceColor(source)),
          ],
        ),
      ),
      if (modules.isEmpty)
        const RoleMessageView(message: 'Nothing matches these filters.'),
      for (final module in modules)
        Card(
          // A search opens what it returns.
          key: ValueKey('${module.key}|$narrowed'),
          margin: const EdgeInsets.only(bottom: 8),
          child: ExpansionTile(
            shape: const Border(),
            initiallyExpanded: narrowed,
            title: Text(module.label, style: theme.textTheme.bodySmall),
            subtitle: Text(
              [
                counted(module.features.length, 'feature'),
                '${module.allowedCount} allowed',
                if (module.deniedCount > 0) '${module.deniedCount} denied',
              ].join(' · '),
              style: theme.textTheme.labelLarge,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final feature in module.features)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        feature.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final p in feature.permissions) _chip(theme, p),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  /// Struck through when it is refused.
  Widget _chip(ThemeData theme, EffectivePermission p) {
    final color = _sourceColor(p.source);
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      message: p.sourceDetail.isEmpty
          ? p.source.label
          : '${p.source.label} — ${p.sourceDetail}',
      child: OutlinedChip(
        label: p.actionLabel,
        color: color,
        labelStyle: p.allowed
            ? null
            : theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.lineThrough,
                decorationColor: color,
              ),
      ),
    );
  }
}
