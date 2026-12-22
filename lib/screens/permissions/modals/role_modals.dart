import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/permissions/role_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/role_utils.dart';

/// Opens the create (no [initial]) or edit form. The answer is what to save;
/// the caller saves it.
Future<RoleFormData?> showRoleFormModal(
  BuildContext context, {
  RoleModel? initial,
}) => showAppSheet<RoleFormData>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  requestFocus: false,
  builder: (_) => RoleFormModal(initial: initial),
);

class RoleFormModal extends StatefulWidget {
  final RoleModel? initial;

  const RoleFormModal({super.key, this.initial});

  @override
  State<RoleFormModal> createState() => _RoleFormModalState();
}

class _RoleFormModalState extends State<RoleFormModal> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late bool _isActive = widget.initial?.isActive ?? true;

  bool get _isEdit => widget.initial != null;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      CustomToast.showToast('Role name is required.', type: ToastType.warning);
      return;
    }
    Navigator.pop(
      context,
      RoleFormData(
        name: name,
        description: _description.text.trim(),
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              icon: Icons.admin_panel_settings_outlined,
              title: _isEdit ? 'Edit Role' : 'Create Role',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CustomTextFormField(
                    controller: _name,
                    label: 'Role Name',
                    hint: 'e.g. Finance Manager',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  CustomTextFormField(
                    controller: _description,
                    label: 'Description',
                    hint: 'What is this role for? Who should have it?',
                    minLines: 3,
                    maxLines: 6,
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text('An inactive role grants nothing.'),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_isEdit ? 'Save Changes' : 'Create Role'),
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

/// Shows what deleting [role] costs and answers `true` once confirmed. The
/// caller deletes.
Future<bool> showRoleDeleteModal(
  BuildContext context, {
  required RoleModel role,
  required Future<RoleDeleteImpact> Function() loadImpact,
}) async =>
    await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => RoleDeleteModal(role: role, loadImpact: loadImpact),
    ) ??
    false;

/// The impact is read from the server before anything can be confirmed: who
/// holds the role, and what each of them ends up without (a permission another
/// role or a direct grant still provides is not a loss). When someone does lose
/// access, the role's name has to be typed.
class RoleDeleteModal extends StatefulWidget {
  final RoleModel role;
  final Future<RoleDeleteImpact> Function() loadImpact;

  const RoleDeleteModal({
    super.key,
    required this.role,
    required this.loadImpact,
  });

  @override
  State<RoleDeleteModal> createState() => _RoleDeleteModalState();
}

class _RoleDeleteModalState extends State<RoleDeleteModal> {
  final TextEditingController _confirm = TextEditingController();
  final TextEditingController _memberSearch = TextEditingController();

  RoleDeleteImpact? _impact;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _confirm.dispose();
    _memberSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    RoleDeleteImpact? impact;
    String? error;
    try {
      impact = await widget.loadImpact();
    } on ApiException catch (e) {
      error = e.message ?? 'Could not work out what this delete would change.';
    } catch (_) {
      error = 'Network error. Please check your connection and try again.';
    }
    if (!mounted) return;
    setState(() {
      _impact = impact;
      _error = error;
      _loading = false;
    });
  }

  String get _roleName {
    final name = _impact?.roleName ?? '';
    return name.isEmpty ? widget.role.name : name;
  }

  bool get _needsTypedName => (_impact?.affectedCount ?? 0) > 0;

  bool get _canDelete =>
      !_loading &&
      (_impact?.canDelete ?? false) &&
      (!_needsTypedName || _confirm.text.trim() == _roleName.trim());

  @override
  Widget build(BuildContext context) {
    final impact = _impact;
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
              icon: Icons.delete_outline_rounded,
              title: 'Delete Role',
              onClose: () => Navigator.pop(context),
            ),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      CircularProgressIndicator(),
                      Text('Checking who this affects…'),
                    ],
                  ),
                ),
              )
            else if (impact == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: RoleMessageView(
                  icon: Icons.warning_amber_rounded,
                  message: '${_error ?? ''}\nNothing has been deleted.',
                  onAction: _load,
                ),
              )
            else if (!impact.canDelete)
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverToBoxAdapter(
                  child: RoleNotice.text(
                    color: roleWarningColor,
                    icon: Icons.lock_outline_rounded,
                    message:
                        '$_roleName cannot be deleted. '
                        '${impact.blockedReason ?? ''}',
                  ),
                ),
              )
            else
              ..._impactSlivers(context, impact),
          ],
        ),
      ),
    );
  }

  List<Widget> _impactSlivers(BuildContext context, RoleDeleteImpact impact) {
    final theme = Theme.of(context);
    final affected = impact.affectedCount;
    final accent = affected > 0 ? AppTheme.dangerColor : roleSuccessColor;
    final term = _memberSearch.text.trim().toLowerCase();
    final members = term.isEmpty
        ? impact.members
        : impact.members
              .where(
                (m) =>
                    m.name.toLowerCase().contains(term) ||
                    m.employeeId.toLowerCase().contains(term),
              )
              .toList();

    final notes = [
      if (impact.membersTruncated)
        'Showing the ${impact.members.length} most affected members. The '
            'totals above count everyone.',
      if (impact.hiddenMembersCount > 0)
        '${counted(impact.hiddenMembersCount, 'member')} outside the '
            'companies and locations you can see '
            '${impact.hiddenMembersCount == 1 ? 'is' : 'are'} counted but not '
            'named.',
      if (impact.dormantMembersCount > 0)
        '${counted(impact.dormantMembersCount, 'inactive or expired assignment')} '
            'will also be removed. They grant no access today.',
    ];

    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 16),
        sliver: SliverList.list(
          children: [
            Text.rich(
              TextSpan(
                text: 'You are about to permanently delete ',
                children: [
                  TextSpan(
                    text: _roleName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              spacing: 8,
              children: [
                _figure('Lose access', '$affected', accent),
                _figure(
                  'Permissions lost',
                  '${impact.permissionsLostTotal}',
                  accent,
                ),
                _figure(
                  'Role grants',
                  '${impact.permissionsCount}',
                  AppTheme.primaryColor,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (affected == 0)
              RoleNotice.text(
                color: roleSuccessColor,
                icon: Icons.check_circle_outline_rounded,
                message: impact.membersCount == 0
                    ? 'Nobody holds this role, so nobody loses access.'
                    : !impact.roleIsActive
                    ? 'This role is inactive and grants nothing today, so '
                          'nobody loses access.'
                    : 'Every member keeps these permissions through another '
                          'role or a direct grant.',
              )
            else
              RoleNotice.text(
                color: AppTheme.dangerColor,
                icon: Icons.warning_amber_rounded,
                message:
                    '${counted(affected, 'member')} of ${impact.membersCount} '
                    'will lose permissions that nothing else gives them.'
                    '${impact.unaffectedCount > 0 ? ' ${counted(impact.unaffectedCount, 'member')} keep${impact.unaffectedCount == 1 ? 's' : ''} everything through other roles or direct grants.' : ''}',
              ),
            if (impact.members.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Members of this role',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (impact.members.length > 6) ...[
                const SizedBox(height: 8),
                CustomTextFormField(
                  controller: _memberSearch,
                  hint: 'Find a member…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
      SliverList.builder(
        itemCount: members.length,
        itemBuilder: (context, index) => _MemberImpactTile(
          key: ValueKey(members[index].id),
          member: members[index],
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        sliver: SliverList.list(
          children: [
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $note', style: theme.textTheme.labelLarge),
              ),
            if (_needsTypedName) ...[
              const SizedBox(height: 8),
              CustomTextFormField(
                controller: _confirm,
                label: 'Type "$_roleName" to confirm',
                hint: _roleName,
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'This action can not be undone.',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _canDelete ? () => Navigator.pop(context, true) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.dangerColor,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.delete_rounded),
              label: const Text('Delete role'),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _figure(String label, String value, Color color) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: color.withAlpha(80)),
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(color: color),
            ),
            Text(
              label,
              style: theme.textTheme.labelMedium,
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberImpactTile extends StatelessWidget {
  final RoleImpactMember member;

  const _MemberImpactTile({super.key, required this.member});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = Text(member.name, style: theme.textTheme.bodySmall);
    final subtitle = Text(
      [
        member.employeeId,
        if (member.lostCount == 0)
          member.isSuperuser
              ? 'Superuser — keeps everything'
              : 'Keeps everything'
        else ...[
          'loses ${member.lostCount}',
          if (member.keptCount > 0) 'keeps ${member.keptCount}',
        ],
      ].join(' · '),
      style: theme.textTheme.labelLarge?.copyWith(
        color: member.lostCount == 0 ? roleSuccessColor : AppTheme.dangerColor,
      ),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: member.lostCount == 0
          ? ListTile(dense: true, title: title, subtitle: subtitle)
          : ExpansionTile(
              dense: true,
              shape: const Border(),
              title: title,
              subtitle: subtitle,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final feature in member.lost)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text.rich(
                      TextSpan(
                        text: '${feature.label}: ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        children: [
                          TextSpan(
                            text: feature.actions.join(', '),
                            style: const TextStyle(
                              fontWeight: FontWeight.normal,
                              color: AppTheme.dangerColor,
                            ),
                          ),
                        ],
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
              ],
            ),
    );
  }
}
