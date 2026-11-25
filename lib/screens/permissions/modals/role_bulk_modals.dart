import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/audit_history_models.dart';
import '../../../models/permissions/role_access_models.dart';
import '../../../providers/permissionProviders/role_bulk_providers.dart';
import '../../../repositories/permissionRepositories/role_management_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/role_utils.dart';

/// Grant-all / revoke-all for the roles in [roleIds], or for every role with
/// [allRoles]. Answers whether anything was changed.
Future<bool> showRoleBulkAccessModal(
  BuildContext context, {
  required RoleManagementRepository repository,
  required BulkAccessMode initialMode,
  List<int> roleIds = const [],
  List<String> roleNames = const [],
  bool allRoles = false,
  required bool canGrant,
  required bool canRevoke,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => RoleBulkAccessModal(
        repository: repository,
        initialMode: initialMode,
        roleIds: roleIds,
        roleNames: roleNames,
        allRoles: allRoles,
        canGrant: canGrant,
        canRevoke: canRevoke,
      ),
    ) ??
    false;

class RoleBulkAccessModal extends StatefulWidget {
  final RoleManagementRepository repository;
  final BulkAccessMode initialMode;
  final List<int> roleIds;
  final List<String> roleNames;
  final bool allRoles;
  final bool canGrant;
  final bool canRevoke;

  const RoleBulkAccessModal({
    super.key,
    required this.repository,
    required this.initialMode,
    this.roleIds = const [],
    this.roleNames = const [],
    this.allRoles = false,
    required this.canGrant,
    required this.canRevoke,
  });

  @override
  State<RoleBulkAccessModal> createState() => _RoleBulkAccessModalState();
}

class _RoleBulkAccessModalState extends State<RoleBulkAccessModal> {
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  late final RoleBulkAccessController _controller = RoleBulkAccessController(
    repository: widget.repository,
    initialMode: widget.initialMode,
    roleIds: widget.roleIds,
    allRoles: widget.allRoles,
  );

  @override
  void dispose() {
    _controller.dispose();
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final operation = await _controller.submit();
    if (operation != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _controller.isRevoke
                    ? Icons.remove_moderator_outlined
                    : Icons.verified_user_outlined,
                title:
                    '${_controller.isRevoke ? 'Revoke' : 'Grant'} All Permissions',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(children: _body(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _controller.preview;
    final revoke = _controller.isRevoke;
    final accent = revoke ? AppTheme.dangerColor : roleSuccessColor;
    final names = widget.allRoles || widget.roleNames.isEmpty
        ? preview?.subjectNames ?? const <String>[]
        : widget.roleNames;
    final phrase = preview?.confirmationPhrase;
    final total = widget.allRoles
        ? preview?.subjects ?? 0
        : widget.roleIds.length;

    return [
      if (widget.canGrant && widget.canRevoke) ...[
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<BulkAccessMode>(
            groupValue: _controller.mode,
            children: {
              for (final mode in BulkAccessMode.values)
                mode: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    mode.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.brightness == Brightness.dark
                          ? Colors.white
                          : null,
                    ),
                  ),
                ),
            },
            onValueChanged: (mode) {
              if (mode != null) _controller.setMode(mode);
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
      Text(
        widget.allRoles ? 'All roles' : counted(widget.roleIds.length, 'role'),
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      if (names.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          '${names.take(12).join(', ')}'
          '${total > 12 ? ' +${total - 12} more' : ''}',
          style: theme.textTheme.labelLarge,
        ),
      ],
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Include system roles'),
        subtitle: const Text('Such as the default employee role.'),
        value: _controller.includeSystemRoles,
        onChanged: _controller.setIncludeSystemRoles,
      ),
      const SizedBox(height: 8),
      CustomTextFormField(
        controller: _reason,
        label: revoke ? 'Reason' : 'Reason (optional)',
        isRequired: revoke,
        hint: revoke
            ? 'e.g. Retiring this access'
            : 'e.g. Temporary system administrator',
        onChanged: (value) => _controller.setReason(value ?? ''),
      ),
      const SizedBox(height: 16),
      if (_controller.error != null) ...[
        RoleNotice.text(
          color: AppTheme.dangerColor,
          icon: Icons.error_outline_rounded,
          message: _controller.error!,
        ),
        const SizedBox(height: 12),
      ],
      if (_controller.isPreviewing)
        const Center(child: CircularProgressIndicator())
      else if (preview != null) ...[
        RoleNotice.text(
          color: accent,
          icon: Icons.info_outline_rounded,
          message: preview.subjects == 0
              ? 'No role would be changed.'
              : revoke
              ? '${counted(preview.toRemove, 'permission')} will be removed '
                    'from ${counted(preview.subjects, 'role')}. Members keep '
                    'the role but gain nothing from it.'
              : '${counted(preview.subjects, 'role')} will hold all '
                    '${preview.permissionsTotal} permissions — '
                    '${preview.toGrant} new.',
        ),
        if (preview.skipped.isNotEmpty) ...[
          const SizedBox(height: 12),
          RoleNotice(
            color: roleWarningColor,
            icon: Icons.skip_next_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${preview.skippedCount} skipped',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final item in preview.skipped.take(8))
                  Text('${item.name} — ${item.reason}'),
                if (preview.skippedCount > 8)
                  Text('…and ${preview.skippedCount - 8} more'),
              ],
            ),
          ),
        ],
      ],
      if (phrase != null) ...[
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: _confirm,
          label: 'This affects all roles. Type "$phrase" to confirm',
          hint: phrase,
          onChanged: (value) => _controller.setConfirmText(value ?? ''),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        'A restore point is saved first — you can undo this from Bulk '
        'Operations.',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      ElevatedButton.icon(
        onPressed: _controller.canSubmit ? _submit : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: revoke
              ? AppTheme.dangerColor
              : AppTheme.primaryColor,
          foregroundColor: Colors.white,
        ),
        icon: _controller.isSubmitting
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                revoke
                    ? Icons.remove_moderator_outlined
                    : Icons.verified_user_outlined,
              ),
        label: Text(_controller.mode.label),
      ),
    ];
  }
}

// ── Operations log ──────────────────────────────────────────────────────────

/// The restore points of bulk changes to roles. Answers whether one was undone.
Future<bool> showRoleBulkOperationsModal(
  BuildContext context, {
  required RoleManagementRepository repository,
  required bool Function(String kind) canUndo,
}) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => RoleBulkOperationsModal(
      repository: repository,
      canUndo: canUndo,
      onUndone: () => changed = true,
    ),
  );
  return changed;
}

class RoleBulkOperationsModal extends StatefulWidget {
  final RoleManagementRepository repository;

  /// Whether the user may undo an operation of this kind (`GRANT_ALL` /
  /// `REVOKE_ALL`): the same capability it needed.
  final bool Function(String kind) canUndo;
  final VoidCallback onUndone;

  const RoleBulkOperationsModal({
    super.key,
    required this.repository,
    required this.canUndo,
    required this.onUndone,
  });

  @override
  State<RoleBulkOperationsModal> createState() =>
      _RoleBulkOperationsModalState();
}

class _RoleBulkOperationsModalState extends State<RoleBulkOperationsModal> {
  late final RoleBulkOperationsController _controller =
      RoleBulkOperationsController(repository: widget.repository);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load();
    });
  }

  Future<bool> _confirm({
    required String title,
    required String label,
    required Color color,
    required Widget content,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(label),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _undo(BulkOperation operation) async {
    final proceed = await _confirm(
      title: 'Undo operation #${operation.id}?',
      label: 'Undo',
      color: roleWarningColor,
      content: Text(
        'Restore everything it changed to how it was before it ran. The undo '
        'is itself recorded, so it can be reversed too.\n\n'
        '${operation.label} — ${counted(operation.subjects, 'role')}',
      ),
    );
    if (!proceed) return;
    final outcome = await _controller.undo(operation.id);
    if (outcome.undone) widget.onUndone();
    if (outcome.conflicts.isEmpty || !mounted) return;

    final force = await _confirm(
      title: 'Later changes would be lost',
      label: 'Force undo',
      color: AppTheme.dangerColor,
      content: Text(
        'Later changes touched the same roles:\n'
        '${outcome.conflicts.map((c) => '• #${c.id} ${c.operation.replaceAll('_', ' ').toLowerCase()} — ${roleDateTime(c.createdAt)}').join('\n')}'
        '\n\nForcing the undo discards those changes for the overlapping '
        'roles as well.',
      ),
    );
    if (!force) return;
    final forced = await _controller.undo(operation.id, force: true);
    if (forced.undone) widget.onUndone();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.manage_history_rounded,
                title: 'Bulk Access Operations',
                onClose: () => Navigator.pop(context),
              ),
              ..._body(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    switch (_controller.status) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return [fill(const Center(child: CircularProgressIndicator()))];
      case DataUiStatus.error:
        return [
          fill(
            RoleMessageView(
              message: _controller.error ?? 'Failed to load operations',
              onAction: _controller.load,
            ),
          ),
        ];
      case DataUiStatus.empty:
        return [
          fill(const RoleMessageView(message: 'No bulk operations yet.')),
        ];
      case DataUiStatus.loaded:
        final operations = _controller.operations;
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            sliver: SliverList.builder(
              itemCount: operations.length + (_controller.hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == operations.length) {
                  return TextButton(
                    onPressed: _controller.isLoadingMore
                        ? null
                        : _controller.loadMore,
                    child: Text(
                      _controller.isLoadingMore ? 'Loading…' : 'Load More',
                    ),
                  );
                }
                return _operationCard(context, operations[index]);
              },
            ),
          ),
        ];
    }
  }

  Widget _operationCard(BuildContext context, BulkOperation operation) {
    final theme = Theme.of(context);
    final color = switch (operation.operation) {
      'GRANT_ALL' => roleSuccessColor,
      'REVOKE_ALL' => AppTheme.dangerColor,
      _ => Colors.blueGrey,
    };
    final names = operation.subjectNames;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#${operation.id} · ${operation.label}'
                    '${operation.undoOf != null ? ' of #${operation.undoOf}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
                if (!operation.canUndo)
                  Text('Undone', style: theme.textTheme.labelLarge),
              ],
            ),
            Text(
              operation.targetAll
                  ? 'All roles (${operation.subjects})'
                  : counted(operation.subjects, 'role'),
              style: theme.textTheme.bodySmall,
            ),
            if (names.isNotEmpty)
              Text(
                '${names.take(3).join(', ')}'
                '${operation.subjects > 3 ? ' +${operation.subjects - 3}' : ''}',
                style: theme.textTheme.labelLarge,
              ),
            if (operation.reason.isNotEmpty)
              Text(
                'Reason: ${operation.reason}',
                style: theme.textTheme.labelLarge,
              ),
            Text(
              '${operation.performedBy ?? 'System'} · '
              '${roleDateTime(operation.createdAt)}',
              style: theme.textTheme.labelMedium,
            ),
            if (operation.canUndo && widget.canUndo(operation.permissionKind))
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _controller.undoingId == null
                      ? () => _undo(operation)
                      : null,
                  icon: _controller.undoingId == operation.id
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.undo_rounded),
                  label: const Text('Undo'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Access change log ───────────────────────────────────────────────────────

Future<void> showAccessLogModal(
  BuildContext context, {
  required RoleManagementRepository repository,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  requestFocus: false,
  builder: (_) => AccessLogModal(repository: repository),
);

class AccessLogModal extends StatefulWidget {
  final RoleManagementRepository repository;

  const AccessLogModal({super.key, required this.repository});

  @override
  State<AccessLogModal> createState() => _AccessLogModalState();
}

class _AccessLogModalState extends State<AccessLogModal> {
  static const Map<String?, String> _actions = {
    null: 'All actions',
    'GRANT': 'Granted',
    'REVOKE': 'Revoked',
    'DENY': 'Denied',
    'ASSIGN': 'Role assigned',
    'UNASSIGN': 'Role removed',
    'SYNC': 'Registry sync',
  };

  late final AccessLogController _controller = AccessLogController(
    repository: widget.repository,
  );
  final TextEditingController _actor = TextEditingController();
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _actor.dispose();
    _search.dispose();
    super.dispose();
  }

  void _debounced(VoidCallback run) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (mounted) run();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: Icons.fact_check_outlined,
                    title: 'Access Change Log',
                    onClose: () => Navigator.pop(context),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
                    sliver: SliverList.list(children: _filters(context)),
                  ),
                  ..._entries(),
                ],
              ),
            ),
            if (_controller.totalPages > 1) _pager(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _filters(BuildContext context) => [
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final entry in _actions.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: _controller.action == entry.key,
            onSelected: (_) => _controller.selectAction(entry.key),
          ),
      ],
    ),
    const SizedBox(height: 8),
    CustomTextFormField(
      controller: _actor,
      hint: 'Filter by who changed it…',
      prefixIcon: const Icon(Icons.person_search_outlined),
      onChanged: (value) => _debounced(() => _controller.setActor(value ?? '')),
    ),
    const SizedBox(height: 8),
    CustomTextFormField(
      controller: _search,
      hint: 'Search role, feature or action…',
      prefixIcon: const Icon(Icons.search_rounded),
      onChanged: (value) =>
          _debounced(() => _controller.setSearch(value ?? '')),
    ),
    const SizedBox(height: 8),
  ];

  List<Widget> _entries() {
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    return switch (_controller.status) {
      DataUiStatus.initial || DataUiStatus.loading => [
        fill(const Center(child: CircularProgressIndicator())),
      ],
      DataUiStatus.error => [
        fill(
          RoleMessageView(
            message: _controller.error ?? 'Failed to load the access log',
            onAction: () => _controller.load(page: _controller.page),
          ),
        ),
      ],
      DataUiStatus.empty => [
        fill(
          const RoleMessageView(
            message: 'No access changes match these filters.',
          ),
        ),
      ],
      DataUiStatus.loaded => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
          sliver: SliverList.builder(
            itemCount: _controller.entries.length,
            itemBuilder: (context, index) =>
                _AccessLogCard(entry: _controller.entries[index]),
          ),
        ),
      ],
    };
  }

  Widget _pager(BuildContext context) => SafeArea(
    top: false,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        IconButton(
          tooltip: 'Previous page',
          onPressed:
              _controller.page > 1 && _controller.status != DataUiStatus.loading
              ? () => _controller.load(page: _controller.page - 1)
              : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text(
          'Page ${_controller.page} of ${_controller.totalPages}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        IconButton(
          tooltip: 'Next page',
          onPressed:
              _controller.page < _controller.totalPages &&
                  _controller.status != DataUiStatus.loading
              ? () => _controller.load(page: _controller.page + 1)
              : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    ),
  );
}

/// One change in the log: what happened, who did it and when; the field
/// changes, when there are any, behind a tap.
class _AccessLogCard extends StatelessWidget {
  final AuditHistoryEntry entry;

  const _AccessLogCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (entry.action) {
      'GRANT' => roleSuccessColor,
      'REVOKE' => roleWarningColor,
      'DENY' => AppTheme.dangerColor,
      'ASSIGN' => AppTheme.primaryColor,
      _ => Colors.blueGrey,
    };
    final ip = entry.ipAddress;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        GenericChip(
          label: entry.actionDisplay ?? entry.action ?? 'Change',
          color: color,
        ),
        Text(
          entry.summary ?? entry.operation ?? '',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
    final subtitle = Text(
      [
        entry.performedBy ?? 'System',
        roleDateTime(entry.timestamp),
        if (ip != null && ip != 'Unknown') ip,
      ].join(' · '),
      style: theme.textTheme.labelMedium,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: entry.changesMade.isEmpty
          ? ListTile(title: title, subtitle: subtitle)
          : ExpansionTile(
              shape: const Border(),
              title: title,
              subtitle: subtitle,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final change in entry.changesMade)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      change.display ??
                          '${change.fieldName ?? change.field}: '
                              '${change.oldValue} → ${change.newValue}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
              ],
            ),
    );
  }
}
