import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/permissions/employee_access_models.dart';
import '../../../models/permissions/role_access_models.dart';
import '../../../models/permissions/role_models.dart';
import '../../../providers/permissionProviders/employee_bulk_access_controller.dart';
import '../../../repositories/permissionRepositories/employee_permission_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../shared/bulk_access_sheet.dart';
import '../utils/role_utils.dart';

/// Grant-all / revoke-all for the people in [userIds], or for everyone with
/// [allEmployees]. Answers whether anything was changed.
Future<bool> showEmployeeBulkAccessModal(
  BuildContext context, {
  required EmployeePermissionRepository repository,
  required BulkAccessMode initialMode,
  List<String> userIds = const [],
  List<String> names = const [],
  bool allEmployees = false,
  required bool canGrant,
  required bool canRevoke,
}) async =>
    await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          BulkAccessSheet<UserBulkPreview, EmployeeBulkAccessController>(
            createController: () => EmployeeBulkAccessController(
              repository: repository,
              initialMode: initialMode,
              userIds: userIds,
              allEmployees: allEmployees,
            ),
            canGrant: canGrant,
            canRevoke: canRevoke,
            targetLabel: allEmployees
                ? 'All employees'
                : counted(userIds.length, 'employee'),
            names: allEmployees ? const [] : names,
            total: allEmployees ? null : userIds.length,
            everyone: 'all employees',
            revokeReasonHint: 'e.g. Employee offboarding',
            grantReasonHint: 'e.g. Temporary system administrator',
            options: _options,
            nothingMessage: 'No employee would be changed.',
            impact: _impact,
          ),
    ) ??
    false;

List<Widget> _options(EmployeeBulkAccessController controller) {
  Widget toggle(
    String title,
    bool value,
    ValueChanged<bool>? onChanged, [
    String? subtitle,
  ]) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    value: value,
    onChanged: onChanged,
  );

  if (!controller.isRevoke) {
    return [
      toggle(
        'Also lift explicit deny rules',
        controller.liftDenies,
        controller.setLiftDenies,
      ),
    ];
  }
  return [
    toggle(
      'Also remove role assignments',
      controller.includeRoles,
      controller.setIncludeRoles,
      'Explicit deny rules are always kept.',
    ),
    toggle(
      'Also remove default permissions',
      controller.includeDefaults,
      controller.includeRoles ? controller.setIncludeDefaults : null,
      'Workspace, leave, loans and payslips.',
    ),
  ];
}

String _impact(
  EmployeeBulkAccessController controller,
  UserBulkPreview preview,
) {
  final who = counted(preview.subjects, 'employee');
  if (!controller.isRevoke) {
    return [
      '$who will hold all ${preview.permissionsTotal} permissions — '
          '${counted(preview.toGrant, 'new direct grant')}.',
      if (preview.denies > 0)
        controller.liftDenies
            ? '${counted(preview.denies, 'explicit deny rule')} will be lifted.'
            : '${counted(preview.denies, 'explicit deny rule')} stay in force '
                  'and still block those actions.',
    ].join('\n');
  }
  return [
    '${counted(preview.grantsToRemove, 'direct grant')}'
        '${controller.includeRoles ? ' and ${counted(preview.rolesToRemove, 'role assignment')}' : ''}'
        ' will be removed from $who.',
    if (controller.includeRoles &&
        !controller.includeDefaults &&
        preview.defaultRoleHolders > 0)
      'Default permissions are kept for the ${preview.defaultRoleHolders} who '
          'hold them.',
    if (controller.includeDefaults)
      'Default permissions are removed too — these employees lose their '
          'workspace, leave, loan and payslip access.',
    if (preview.deniesKept > 0)
      '${counted(preview.deniesKept, 'explicit deny rule')} are kept.',
  ].join('\n');
}

// ── Roles for many people ───────────────────────────────────────────────────

typedef RoleAssignSubmit =
    Future<bool> Function({List<int> add, List<int> remove});

/// Add roles to, or remove them from, the picked employees. Answers whether it
/// was done.
Future<bool> showEmployeeRoleAssignModal(
  BuildContext context, {
  required List<String> userIds,
  required List<String> names,
  required Future<List<RoleModel>> Function() loadRoles,
  required RoleAssignSubmit submit,
}) async =>
    await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeRoleAssignModal(
        userIds: userIds,
        names: names,
        loadRoles: loadRoles,
        submit: submit,
      ),
    ) ??
    false;

class EmployeeRoleAssignModal extends StatefulWidget {
  final List<String> userIds;
  final List<String> names;
  final Future<List<RoleModel>> Function() loadRoles;
  final RoleAssignSubmit submit;

  const EmployeeRoleAssignModal({
    super.key,
    required this.userIds,
    required this.names,
    required this.loadRoles,
    required this.submit,
  });

  @override
  State<EmployeeRoleAssignModal> createState() =>
      _EmployeeRoleAssignModalState();
}

class _EmployeeRoleAssignModalState extends State<EmployeeRoleAssignModal> {
  final TextEditingController _search = TextEditingController();
  final Set<int> _picked = {};
  List<RoleModel>? _roles;
  String? _error;
  bool _remove = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final roles = await widget.loadRoles();
      if (mounted) {
        setState(() => _roles = roles.where((r) => r.isActive).toList());
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Failed to load roles');
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load roles');
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final ids = _picked.toList();
    final done = await widget.submit(
      add: _remove ? const [] : ids,
      remove: _remove ? ids : const [],
    );
    if (!mounted) return;
    if (done) {
      Navigator.pop(context, true);
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final people = counted(widget.userIds.length, 'employee');
    final roles = _roles;
    final term = _search.text.trim().toLowerCase();
    final visible = [
      for (final r in roles ?? const <RoleModel>[])
        if (r.name.toLowerCase().contains(term)) r,
    ];
    final pickedNames = [
      for (final r in roles ?? const <RoleModel>[])
        if (_picked.contains(r.id)) r.name,
    ];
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

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.group_add_outlined,
              title: _remove ? 'Remove Roles' : 'Assign Roles',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoSlidingSegmentedControl<bool>(
                      groupValue: _remove,
                      children: {
                        false: segment('Add roles'),
                        true: segment('Remove roles'),
                      },
                      onValueChanged: (value) {
                        if (value != null) setState(() => _remove = value);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$people selected',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (widget.names.isNotEmpty)
                    Text(
                      '${widget.names.take(12).join(', ')}'
                      '${widget.names.length > 12 ? ' +${widget.names.length - 12} more' : ''}',
                      style: theme.textTheme.labelLarge,
                    ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _search,
                    hint: 'Search roles…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            if (_error != null)
              SliverToBoxAdapter(
                child: RoleMessageView(message: _error!, onAction: _load),
              )
            else if (roles == null)
              const SliverToBoxAdapter(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visible.isEmpty)
              const SliverToBoxAdapter(
                child: RoleMessageView(message: 'No active roles found.'),
              )
            else
              SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final role = visible[index];
                  return CheckboxListTile(
                    key: ValueKey(role.id),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _picked.contains(role.id),
                    onChanged: (_) => setState(() {
                      if (!_picked.remove(role.id)) _picked.add(role.id);
                    }),
                    title: Text(role.name, style: theme.textTheme.bodySmall),
                    subtitle: Text(
                      counted(role.permissionsCount, 'permission'),
                      style: theme.textTheme.labelMedium,
                    ),
                  );
                },
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  if (pickedNames.isNotEmpty) ...[
                    RoleNotice.text(
                      color: _remove ? AppTheme.dangerColor : roleSuccessColor,
                      icon: Icons.info_outline_rounded,
                      message:
                          '$people will ${_remove ? 'lose' : 'gain'} '
                          '${pickedNames.join(', ')}.',
                    ),
                    const SizedBox(height: 12),
                  ],
                  ElevatedButton.icon(
                    onPressed: _picked.isEmpty || _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _remove
                          ? AppTheme.dangerColor
                          : AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    icon: _submitting
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(_remove ? 'Remove roles' : 'Assign roles'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
