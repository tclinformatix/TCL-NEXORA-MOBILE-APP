import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../providers/salaryProviders/salary_structure_form_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import 'salary_structure_form_modal.dart' show SalaryComponentOptionRow;

// ── Clone ─────────────────────────────────────────────────────────────────────

/// Asks for the name of a copy of [structureName] and returns it, or `null`
/// when the dialog was cancelled. The caller makes the call, so a second tap
/// can't repeat it from in here (a repeated clone would make two copies).
Future<String?> askSalaryStructureCloneName(
  BuildContext context, {
  required String structureName,
  String? summary,
}) {
  return showAppDialog<String>(
    context: context,
    builder: (_) =>
        _CloneDialog(structureName: structureName, summary: summary),
  );
}

class _CloneDialog extends StatefulWidget {
  final String structureName;
  final String? summary;

  const _CloneDialog({required this.structureName, this.summary});

  @override
  State<_CloneDialog> createState() => _CloneDialogState();
}

class _CloneDialogState extends State<_CloneDialog> {
  /// `SalaryStructure.structure_name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final suggestion = '${widget.structureName} (Copy)';
    _nameController = TextEditingController(
      text: suggestion.length > _nameMaxLength
          ? suggestion.substring(0, _nameMaxLength)
          : suggestion,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ActionConfirmationDialog(
      icon: Icons.copy_rounded,
      primaryColor: AppTheme.primaryColor,
      title: 'Clone Salary Structure',
      subtitle:
          widget.summary ??
          'A new structure with the same pay, grade and components will be '
              'created. Employees are not copied.',
      formKey: _formKey,
      content: CustomTextFormField(
        controller: _nameController,
        isRequired: true,
        label: 'New Structure Name',
        hint: 'Name of the copy',
        inputFormatters: [LengthLimitingTextInputFormatter(_nameMaxLength)],
        validator: (value) => (value ?? '').trim().isEmpty
            ? 'Please enter a name for the copy'
            : null,
      ),
      isIrreversible: false,
      confirmLabel: 'Clone',
      confirmIcon: Icons.copy_rounded,
      onConfirm: () => Navigator.pop(context, _nameController.text.trim()),
    );
  }
}

// ── Add allowances / deductions ───────────────────────────────────────────────

/// Picks allowance or deduction types to add to a structure and pops their ids
/// (the caller sends them, together with the ones it already has).
///
/// [excludedIds] are the types the structure already holds, left out of the
/// list. The list is the company's paged, server-searched one (every type,
/// active or not — the server refuses an inactive one with its own message).
class SalaryStructureAddComponentsModal extends StatelessWidget {
  final int companyId;
  final String structureName;
  final bool allowances;
  final Set<int> excludedIds;

  const SalaryStructureAddComponentsModal({
    super.key,
    required this.companyId,
    required this.structureName,
    required this.allowances,
    required this.excludedIds,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructurePickerProvider(
        repository: context.read<SalaryStructureRepository>(),
        companyId: companyId,
        kind: allowances
            ? SalaryStructurePickerKind.allowances
            : SalaryStructurePickerKind.deductions,
      ),
      child: _AddComponentsSheet(
        structureName: structureName,
        allowances: allowances,
        excludedIds: excludedIds,
      ),
    );
  }
}

class _AddComponentsSheet extends StatefulWidget {
  final String structureName;
  final bool allowances;
  final Set<int> excludedIds;

  const _AddComponentsSheet({
    required this.structureName,
    required this.allowances,
    required this.excludedIds,
  });

  @override
  State<_AddComponentsSheet> createState() => _AddComponentsSheetState();
}

class _AddComponentsSheetState extends State<_AddComponentsSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<SalaryComponentOption> _selected = [];

  String get _noun => widget.allowances ? 'Allowance' : 'Deduction';
  Color get _color => widget.allowances ? Colors.green : Colors.orange;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryStructurePickerProvider>().load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryStructurePickerProvider>().search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructurePickerProvider>();
    final theme = Theme.of(context);
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final options = provider.components
        .where((c) => !widget.excludedIds.contains(c.id))
        .toList(growable: false);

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
              icon: Icons.add_circle_outline_rounded,
              title: 'Add ${_noun}s',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Pick the ${_noun.toLowerCase()} types to add to '
                    '${widget.structureName}. Types it already has are left '
                    'out.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  MultiSelectSearchableDropdown<SalaryComponentOption>(
                    label: '${_noun}s to add',
                    icon: widget.allowances
                        ? Icons.add_circle_outline_rounded
                        : Icons.remove_circle_outline_rounded,
                    hint: 'Search by name or code…',
                    searchHint: 'Search by name or code…',
                    options: options,
                    selectedItems: _selected,
                    idOf: (o) => o.id,
                    chipLabel: (o) => o.name,
                    isLoading: loading,
                    hasMore: provider.hasMore,
                    isLoadingMore: provider.isLoadingMore,
                    onLoadMore: provider.loadMore,
                    searchController: _searchController,
                    onSearchChanged: _onSearch,
                    onChanged: (next) => setState(() => _selected = next),
                    optionBuilder: (context, option, isSelected) =>
                        SalaryComponentOptionRow(option: option, color: _color),
                  ),
                  if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        provider.error!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.pop(
                            context,
                            _selected.map((c) => c.id).toList(),
                          ),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      _selected.isEmpty
                          ? 'Add ${_noun}s'
                          : 'Add ${_selected.length} '
                                '$_noun${_selected.length == 1 ? '' : 's'}',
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
