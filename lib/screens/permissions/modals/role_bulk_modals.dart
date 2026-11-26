import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/permissions/role_access_models.dart';
import '../../../providers/permissionProviders/role_bulk_access_controller.dart';
import '../../../repositories/permissionRepositories/role_management_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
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
