import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/permissions/permission_matrix_models.dart';
import '../../../providers/permissionProviders/permission_grid_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/role_utils.dart';

/// The feature × action grid as a phone reads it: modules that open onto their
/// features, each with one toggle per action it offers. Changes are staged and
/// applied together.
///
/// With [directOverrides] it edits one person's grid: cells can also be held
/// through a role or denied, and each opens a menu rather than toggling.
class PermissionGridTab<P extends PermissionGridProvider>
    extends StatefulWidget {
  final bool canEdit;
  final bool directOverrides;

  /// When set, applying asks for an optional reason.
  final void Function(String reason)? onReason;
  final Future<void> Function() onChanged;

  const PermissionGridTab({
    super.key,
    required this.canEdit,
    required this.onChanged,
    this.directOverrides = false,
    this.onReason,
  });

  @override
  State<PermissionGridTab<P>> createState() => _PermissionGridTabState<P>();
}

class _PermissionGridTabState<P extends PermissionGridProvider>
    extends State<PermissionGridTab<P>>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _search = TextEditingController(
    text: context.read<P>().search,
  );
  Timer? _debounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) context.read<P>().setSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    context.read<P>().setSearch('');
  }

  Future<void> _confirmApply(P matrix) async {
    final grants = matrix.draft.grants;
    final revokes = matrix.draft.revokes;
    final denies = matrix.draft.denies;
    final undenies = matrix.draft.undenies;
    var reason = '';
    final hidden = matrix.hiddenChangedFeatureCount;
    final count = matrix.draft.changeCount;

    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        List<Widget> list(
          String title,
          Color color,
          List<PermissionPair> pairs,
        ) => pairs.isEmpty
            ? const []
            : [
                const SizedBox(height: 12),
                Text(
                  '$title (${pairs.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final p in pairs.take(20))
                  Text(
                    '${p.feature}: ${p.action}',
                    style: theme.textTheme.labelLarge,
                  ),
                if (pairs.length > 20)
                  Text(
                    '+${pairs.length - 20} more',
                    style: theme.textTheme.labelMedium,
                  ),
              ];

        return AlertDialog(
          title: Text('Apply ${counted(count, 'permission change')}?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hidden > 0)
                  Text(
                    'Includes changes to ${counted(hidden, 'feature')} not '
                    'shown by the current search.',
                    style: theme.textTheme.bodySmall,
                  ),
                ...list('Access to grant', roleSuccessColor, grants),
                ...list('Access to revoke', AppTheme.dangerColor, revokes),
                ...list('Access to deny', AppTheme.dangerColor, denies),
                ...list('Denies to lift', roleWarningColor, undenies),
                if (widget.onReason != null) ...[
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (value) => reason = value,
                    decoration: const InputDecoration(
                      labelText: 'Reason (optional)',
                    ),
                  ),
                ],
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
    widget.onReason?.call(reason);
    if (await matrix.apply()) await widget.onChanged();
  }

  /// Grants or clears one action across every listed feature.
  void _openColumnSheet(P matrix) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 8,
          ),
          child: ListenableBuilder(
            listenable: matrix,
            builder: (context, _) => CustomScrollView(
              shrinkWrap: true,
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.checklist_rounded,
                  title: 'An action on all listed features',
                  onClose: () => Navigator.pop(sheetContext),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      for (final action in matrix.shown?.actions ?? const [])
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(action.label),
                          value: matrix.isActionFullyGranted(action.name),
                          onChanged: (value) =>
                              matrix.setAction(action.name, value == true),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final matrix = context.watch<P>();
    final canEdit = widget.canEdit;
    final data = matrix.shown;
    final changes = matrix.draft.changeCount;
    final hidden = matrix.hiddenChangedFeatureCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: CustomTextFormField(
                  controller: _search,
                  hint: 'Search feature or action…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _search.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                ),
              ),
              _menu(matrix, canEdit),
            ],
          ),
        ),
        if (data != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    '${matrix.full?.grantedTotal ?? 0} granted · '
                    '${counted(data.features.length, 'feature')} listed',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                if (matrix.status == DataUiStatus.loading)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: matrix.load,
            child: _grid(matrix, canEdit),
          ),
        ),
        if (changes > 0)
          RoleStagedChangesBar(
            summary:
                '${counted(changes, 'unsaved change')}'
                '${hidden > 0 ? ' ($hidden hidden by search)' : ''}',
            busy: matrix.isSubmitting,
            onDiscard: matrix.discard,
            onApply: () => _confirmApply(matrix),
          ),
      ],
    );
  }

  Widget _menu(P matrix, bool canEdit) {
    final data = matrix.shown;
    final canExpand = matrix.search.isEmpty && (data?.modules.length ?? 0) > 1;
    final entries = <PopupMenuEntry<void>>[
      if (canExpand)
        PopupMenuItem(
          onTap: () => matrix.setAllExpanded(!matrix.allExpanded),
          child: Text(matrix.allExpanded ? 'Collapse all' : 'Expand all'),
        ),
      if (canEdit) ...[
        PopupMenuItem(
          onTap: matrix.applyStandardSet,
          child: const Text('Standard set (view, create, update, delete)'),
        ),
        PopupMenuItem(
          onTap: () => _openColumnSheet(matrix),
          child: const Text('Grant or clear an action…'),
        ),
      ],
    ];
    return PopupMenuButton<void>(
      tooltip: 'Permission actions',
      enabled: data != null && entries.isNotEmpty,
      itemBuilder: (_) => entries,
    );
  }

  Widget _grid(P matrix, bool canEdit) {
    final data = matrix.shown;
    Widget fill(Widget child) => CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );

    if (matrix.status == DataUiStatus.error) {
      return fill(
        RoleMessageView(
          message: matrix.error ?? 'Failed to load permissions',
          onAction: matrix.load,
        ),
      );
    }
    if (data == null) {
      return fill(const Center(child: CircularProgressIndicator()));
    }
    if (data.features.isEmpty) {
      return fill(
        const RoleMessageView(message: 'No features match this search.'),
      );
    }

    // Module headings, each followed by its features when open.
    final entries = <Object>[
      for (final module in data.modules) ...[
        module,
        if (matrix.isExpanded(module.key)) ...module.features,
      ],
    ];

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (widget.directOverrides)
          const SliverToBoxAdapter(child: _OverrideLegend()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) => switch (entries[index]) {
              final MatrixModule module => _moduleHeader(matrix, module),
              final MatrixFeature feature => _featureTile(
                matrix,
                data.actions,
                feature,
                canEdit,
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }

  Widget _moduleHeader(P matrix, MatrixModule module) {
    final theme = Theme.of(context);
    var granted = 0;
    var changed = 0;
    for (final feature in module.features) {
      for (final action in feature.cells.keys) {
        if (isGrantedState(matrix.draft.stateOf(feature, action))) granted++;
        if (matrix.draft.isChanged(feature.name, action)) changed++;
      }
    }
    final collapsible =
        matrix.search.isEmpty && (matrix.shown?.modules.length ?? 0) > 1;

    return InkWell(
      key: ValueKey('module-${module.key}'),
      onTap: collapsible ? () => matrix.toggleModule(module.key) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          spacing: 8,
          children: [
            if (collapsible)
              Icon(
                matrix.isExpanded(module.key)
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 20,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    module.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${counted(module.features.length, 'feature')} · '
                    '$granted granted',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            if (changed > 0)
              GenericChip(label: '$changed unsaved', color: roleWarningColor),
          ],
        ),
      ),
    );
  }

  /// A person's cell: the menu offers what can be done from where it stands.
  /// What a role gives can only be denied.
  Widget _overrideCell(
    P matrix,
    MatrixFeature feature,
    MatrixAction action,
    bool canEdit,
  ) {
    final current = matrix.draft.stateOf(feature, action.name);
    final original = matrix.draft.originalOf(feature, action.name);
    final changed = matrix.draft.isChanged(feature.name, action.name);
    final chip = _OverrideChip(
      label: action.label,
      state: current ?? cellNone,
      changed: changed,
    );
    if (!canEdit) return chip;

    PopupMenuItem<void> item(String label, String? next) => PopupMenuItem(
      onTap: () => matrix.setCell(feature, action.name, next),
      child: Text(label),
    );
    return PopupMenuButton<void>(
      tooltip: '${action.label} of ${feature.label}',
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        if (original != cellInherited) ...[
          if (current != cellGranted) item('Grant directly', cellGranted),
          if (current == cellGranted) item('Remove direct grant', cellNone),
        ],
        if (current != cellDenied) item('Deny', cellDenied),
        if (current == cellDenied && original == cellDenied)
          item('Lift deny', cellNone),
        if (changed) item('Undo change', null),
      ],
      child: chip,
    );
  }

  Widget _featureTile(
    P matrix,
    List<MatrixAction> actions,
    MatrixFeature feature,
    bool canEdit,
  ) {
    final theme = Theme.of(context);
    final isMatch = feature.searchMatch == 'match';
    final isParent = feature.searchMatch == 'ancestor';

    return Padding(
      key: ValueKey('feature-${feature.name}'),
      padding: EdgeInsets.only(left: 12.0 * feature.depth.clamp(0, 3)),
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: isMatch
              ? const BorderSide(color: AppTheme.primaryColor)
              : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          feature.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: isParent
                                ? theme.textTheme.labelLarge?.color
                                : null,
                          ),
                        ),
                        Text(
                          [
                            feature.name,
                            if (feature.source != 'hrm') feature.source,
                            if (isParent) 'parent',
                          ].join(' · '),
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  if (canEdit && matrix.draft.canToggleRow(feature))
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: matrix.draft.isRowFullyGranted(feature)
                          ? 'Clear ${feature.label}'
                          : 'Grant all of ${feature.label}',
                      onPressed: () => matrix.toggleRow(feature),
                      icon: Icon(
                        matrix.draft.isRowFullyGranted(feature)
                            ? Icons.remove_done_rounded
                            : Icons.done_all_rounded,
                        size: 20,
                      ),
                    ),
                ],
              ),
              if (feature.cells.isEmpty)
                Text(
                  'No permissions of its own',
                  style: theme.textTheme.labelMedium,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    // The grid's column order, not the cell map's.
                    for (final action in actions)
                      if (feature.cells.containsKey(action.name))
                        if (widget.directOverrides)
                          _overrideCell(matrix, feature, action, canEdit)
                        else
                          _ActionToggle(
                            label: action.label,
                            granted: isGrantedState(
                              matrix.draft.stateOf(feature, action.name),
                            ),
                            changed: matrix.draft.isChanged(
                              feature.name,
                              action.name,
                            ),
                            onTap: canEdit
                                ? () => matrix.toggleCell(feature, action.name)
                                : null,
                          ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One cell of a role's grid: filled when granted, ringed amber while unsaved.
class _ActionToggle extends StatelessWidget {
  final String label;
  final bool granted;
  final bool changed;
  final VoidCallback? onTap;

  const _ActionToggle({
    required this.label,
    required this.granted,
    required this.changed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = granted ? AppTheme.primaryColor : Colors.blueGrey;
    return Semantics(
      checked: granted,
      button: onTap != null,
      child: Material(
        color: granted ? color.withAlpha(35) : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: changed ? roleWarningColor : color.withAlpha(90),
            width: changed ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Icon(
                  granted
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: 16,
                  color: color,
                ),
                Flexible(child: Text(label, style: theme.textTheme.labelLarge)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A cell of a person's grid: direct, held through a role, denied or not held.
class _OverrideChip extends StatelessWidget {
  final String label;
  final String state;
  final bool changed;

  const _OverrideChip({
    required this.label,
    required this.state,
    required this.changed,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      cellGranted => AppTheme.primaryColor,
      cellDenied => AppTheme.dangerColor,
      _ => Colors.blueGrey,
    };
    final meaning = switch (state) {
      cellGranted => 'granted directly',
      cellInherited => 'from a role',
      cellDenied => 'denied',
      _ => 'not held',
    };
    return Semantics(
      label: '$label, $meaning',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: ShapeDecoration(
          color: state == cellNone ? Colors.transparent : color.withAlpha(35),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: changed ? roleWarningColor : color.withAlpha(90),
              width: changed ? 2 : 1,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(
              switch (state) {
                cellGranted || cellInherited => Icons.check_box_rounded,
                cellDenied => Icons.block_rounded,
                _ => Icons.check_box_outline_blank_rounded,
              },
              size: 16,
              color: color,
            ),
            Flexible(
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverrideLegend extends StatelessWidget {
  const _OverrideLegend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    Widget key(IconData icon, Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 14, color: color),
        Text(label, style: style),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'Tap a permission to grant or deny it directly. A deny overrides '
            'what a role gives.',
            style: style,
          ),
          Wrap(
            spacing: 12,
            children: [
              key(Icons.check_box_rounded, AppTheme.primaryColor, 'Direct'),
              key(Icons.check_box_rounded, Colors.blueGrey, 'From a role'),
              key(Icons.block_rounded, AppTheme.dangerColor, 'Denied'),
            ],
          ),
        ],
      ),
    );
  }
}
