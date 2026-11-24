import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_group_models.dart';
import '../../../providers/payrollProviders/payroll_group_form_provider.dart';
import '../../../repositories/payrollRepositories/payroll_group_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../businessAndCompany/utils/company_group_utils.dart';

// ── Details (read-only) ───────────────────────────────────────────────────────

/// A group with its members. The list row has only the member count, so the
/// sheet asks the server for the members when it opens ([load]).
class PayrollGroupDetailsModal extends StatefulWidget {
  final PayrollGroupModel group;
  final Future<PayrollGroupModel> Function() load;

  const PayrollGroupDetailsModal({
    super.key,
    required this.group,
    required this.load,
  });

  @override
  State<PayrollGroupDetailsModal> createState() =>
      _PayrollGroupDetailsModalState();
}

class _PayrollGroupDetailsModalState extends State<PayrollGroupDetailsModal> {
  late Future<PayrollGroupModel> _future = widget.load();

  void _retry() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = widget.group;
    final description = group.description.trim();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.groups_2_outlined,
              title: 'Payroll Group Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (group.companyName.isNotEmpty)
                        GenericChip(
                          label: group.companyName,
                          color: AppTheme.primaryColor,
                          fontSize: theme.textTheme.labelLarge?.fontSize,
                        ),
                      GenericChip(
                        label: group.isActive ? 'Active' : 'Inactive',
                        color: group.isActive ? Colors.green : Colors.grey,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    group.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Group Information',
                    rows: [
                      InfoRow(
                        icon: Icons.groups_2_outlined,
                        label: 'Members',
                        value: '${group.memberCount}',
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Created',
                        value: formatCompanyGroupDateTime(group.createdAt),
                      ),
                      InfoRow(
                        icon: Icons.update_rounded,
                        label: 'Last Updated',
                        value: formatCompanyGroupDateTime(group.updatedAt),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (description.isNotEmpty) ...[
                    InfoCardDetailed(
                      icon: Icons.notes_rounded,
                      color: Colors.blueGrey,
                      title: 'Description',
                      rows: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            description,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  FutureBuilder<PayrollGroupModel>(
                    future: _future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        final error = snapshot.error;
                        return OutlinedErrorCard(
                          icon: Icons.error_outline_rounded,
                          message: error is ApiException
                              ? error.message ?? 'Failed to load the members'
                              : 'Failed to load the members',
                          isExpanded: true,
                          child: null,
                        );
                      }
                      final members = snapshot.data?.members ?? const [];
                      return InfoCardDetailed(
                        icon: Icons.people_alt_outlined,
                        color: Colors.teal,
                        title: 'Members (${members.length})',
                        rows: [
                          if (members.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Nobody is in this group yet.',
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          else
                            for (final member in members)
                              InfoRow(
                                icon: Icons.person_outline_rounded,
                                label: member.employeeId,
                                value: member.name,
                              ),
                        ],
                      );
                    },
                  ),
                  // Kept so a failed load can be retried without closing.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reload members'),
                    ),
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

// ── Create / edit ─────────────────────────────────────────────────────────────

/// Create and edit form for a payroll group and its members.
///
/// The sheet owns its provider and makes the call, so a refusal stays next to
/// the form: an employee can be in one group only, and picking someone from
/// another group is allowed but confirmed — the first save lists who would move
/// (the warning card, the button turning into "Move N & Save"), the second moves
/// them. Pops the saved [PayrollGroupModel].
class PayrollGroupFormModal extends StatelessWidget {
  final PayrollGroupRepository repository;
  final List<PayrollGroupCompany> companies;
  final int? preselectedCompanyId;
  final PayrollGroupModel? initial;

  const PayrollGroupFormModal({
    super.key,
    required this.repository,
    required this.companies,
    this.preselectedCompanyId,
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PayrollGroupFormProvider(
        repository: repository,
        companyId: preselectedCompanyId ?? companies.firstOrNull?.id,
        initial: initial,
      )..load(),
      child: _PayrollGroupForm(companies: companies, initial: initial),
    );
  }
}

class _PayrollGroupForm extends StatefulWidget {
  final List<PayrollGroupCompany> companies;
  final PayrollGroupModel? initial;

  const _PayrollGroupForm({required this.companies, required this.initial});

  @override
  State<_PayrollGroupForm> createState() => _PayrollGroupFormState();
}

class _PayrollGroupFormState extends State<_PayrollGroupForm> {
  /// `PayrollGroup.name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearch = TextEditingController();

  bool _isActive = true;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _nameController.text = initial.name;
      _descriptionController.text = initial.description;
      _isActive = initial.isActive;
    }
    _nameController.addListener(_rebuild);
    _searchController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    _companySearch.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  Future<void> _submit(PayrollGroupFormProvider provider) async {
    final name = _nameController.text.trim();
    if (provider.companyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a group name');
      return;
    }
    final saved = await provider.save(
      name: name,
      description: _descriptionController.text.trim(),
      isActive: _isActive,
    );
    if (saved == null || !mounted) return;
    Navigator.pop(context, saved);
  }

  /// The employees whose name, id, location or department match the search.
  List<PayrollGroupEmployeeOption> _matching(
    List<PayrollGroupEmployeeOption> all,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return all;
    return [
      for (final e in all)
        if ('${e.name} ${e.employeeId} ${e.location} ${e.department}'
            .toLowerCase()
            .contains(query))
          e,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollGroupFormProvider>();
    final theme = Theme.of(context);
    final initial = widget.initial;

    // The record's own company must resolve even if the list of companies no
    // longer carries it, so the read-only field still names it.
    final companies = List<PayrollGroupCompany>.from(widget.companies);
    if (initial != null && !companies.any((c) => c.id == initial.companyId)) {
      companies.insert(
        0,
        PayrollGroupCompany(
          id: initial.companyId,
          name: initial.companyName.isEmpty
              ? 'Company #${initial.companyId}'
              : initial.companyName,
        ),
      );
    }

    final loadingRecord =
        _isEdit &&
        (provider.recordStatus == DataUiStatus.initial ||
            provider.recordStatus == DataUiStatus.loading);
    final conflicts = provider.conflicts;
    final canSubmit =
        !provider.isSubmitting &&
        !loadingRecord &&
        provider.companyId != null &&
        _nameController.text.trim().isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: _isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Payroll Group' : 'Create Payroll Group',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<PayrollGroupCompany>(
                    label: 'Company',
                    isRequired: true,
                    enabled: !_isEdit,
                    items: companies,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: provider.companyId,
                    searchController: _companySearch,
                    filterLocally: true,
                    onChanged: (value) {
                      if (value != null) provider.selectCompany(value as int);
                      _companySearch.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Group Name',
                    hint: 'e.g. Operators, Drivers',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(_isActive ? 'Active' : 'Inactive'),
                    subtitle: Text(
                      'Only active groups are offered as a payroll filter.',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                  const SizedBox(height: 8),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional',
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 16),

                  _members(context, provider),
                  const SizedBox(height: 8),
                  Text(
                    'Groups only narrow the payroll records sheet and the '
                    'disbursement lists. They never change calculations, '
                    'vouchers or reports. An employee can be in one group at '
                    'a time.',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 16),

                  if (conflicts.isNotEmpty) ...[
                    _conflictCard(context, conflicts),
                    const SizedBox(height: 16),
                  ],
                  if (provider.submitError != null) ...[
                    OutlinedErrorCard(
                      icon: Icons.error_outline_rounded,
                      message: provider.submitError,
                      isExpanded: true,
                      child: null,
                    ),
                    const SizedBox(height: 16),
                  ],

                  ElevatedButton.icon(
                    onPressed: canSubmit ? () => _submit(provider) : null,
                    style: conflicts.isEmpty
                        ? null
                        : ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                          ),
                    icon: provider.isSubmitting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            conflicts.isNotEmpty
                                ? Icons.swap_horiz_rounded
                                : _isEdit
                                ? Icons.check_circle_outline_rounded
                                : Icons.save_rounded,
                          ),
                    label: Text(
                      conflicts.isNotEmpty
                          ? 'Move ${conflicts.length} & Save'
                          : _isEdit
                          ? 'Save Group'
                          : 'Create Group',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _members(BuildContext context, PayrollGroupFormProvider provider) {
    final theme = Theme.of(context);
    final status = provider.employeesStatus;
    final matches = _matching(provider.employees);
    final matchIds = [for (final e in matches) e.id];
    final allMatched =
        matchIds.isNotEmpty && matchIds.every(provider.isSelected);

    Widget body;
    if (provider.companyId == null) {
      body = const _MembersMessage('Pick a company first.');
    } else if (status == DataUiStatus.initial ||
        status == DataUiStatus.loading ||
        (_isEdit &&
            (provider.recordStatus == DataUiStatus.initial ||
                provider.recordStatus == DataUiStatus.loading))) {
      body = const Center(child: CircularProgressIndicator.adaptive());
    } else if (status == DataUiStatus.error) {
      body = _MembersMessage(
        provider.employeesError ?? 'Failed to load the employees',
        onRetry: provider.loadEmployees,
      );
    } else if (_isEdit && provider.recordStatus == DataUiStatus.error) {
      body = _MembersMessage(
        provider.recordError ?? 'Failed to load the group',
        onRetry: provider.load,
      );
    } else if (provider.employees.isEmpty) {
      body = const _MembersMessage('No active employees found.');
    } else if (matches.isEmpty) {
      body = const _MembersMessage('No employee matches the search.');
    } else {
      body = ListView.builder(
        itemCount: matches.length,
        itemBuilder: (context, index) {
          final employee = matches[index];
          final elsewhere = employee.inAnotherGroup(widget.initial?.id);
          return CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            value: provider.isSelected(employee.id),
            onChanged: (_) => provider.toggle(employee.id),
            title: Text(
              '${employee.name} (${employee.employeeId})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (employee.subtitle.isNotEmpty)
                  Text(employee.subtitle, style: theme.textTheme.labelMedium),
                // Saving moves them out of the group they are in.
                if (elsewhere)
                  GenericChip(
                    label: 'In ${employee.groupName}',
                    color: Colors.orange,
                    fontSize: theme.textTheme.labelMedium?.fontSize,
                  ),
              ],
            ),
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Employees (${provider.selectedCount} selected)',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (matchIds.isNotEmpty)
              TextButton(
                onPressed: () =>
                    provider.setMany(matchIds, selected: !allMatched),
                child: Text(allMatched ? 'Clear shown' : 'Select shown'),
              ),
          ],
        ),
        CustomTextFormField(
          controller: _searchController,
          hint: 'Search by name, ID, location…',
          prefixIcon: const Icon(Icons.search_rounded),
          isDense: true,
          maxLines: 1,
        ),
        Container(
          height: 300,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.dividerColor),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: body,
        ),
      ],
    );
  }

  Widget _conflictCard(
    BuildContext context,
    List<PayrollGroupConflict> conflicts,
  ) {
    final theme = Theme.of(context);
    return OutlinedInfoCard(
      icon: Icons.warning_amber_rounded,
      color: Colors.orange,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            '${conflicts.length} employee'
            '${conflicts.length > 1 ? 's are' : ' is'} already in another '
            'group',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final c in conflicts.take(8))
            Text(
              '${c.name} (${c.employeeId}) — ${c.groupName}',
              style: theme.textTheme.labelLarge,
            ),
          if (conflicts.length > 8)
            Text(
              'and ${conflicts.length - 8} more',
              style: theme.textTheme.labelLarge,
            ),
          Text(
            'Saving again moves them to this group.',
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

class _MembersMessage extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _MembersMessage(this.message, {this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
        ],
      ),
    );
  }
}
