import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../../providers/procurementManagementProviders/terms_and_conditions_options.dart';
import '../../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/rich_text/rich_text_controller.dart';
import '../../../widgets/rich_text/rich_text_editor.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// Writes a new template, or changes [record]. [onSave] answers whether the
/// server took it.
class TermsFormModal extends StatefulWidget {
  final TermsAndConditionsRepository repository;
  final String companyId;
  final TermsRecord? record;
  final Future<bool> Function(TermsDraft draft) onSave;

  const TermsFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    required this.onSave,
  });

  @override
  State<TermsFormModal> createState() => _TermsFormModalState();
}

class _TermsFormModalState extends State<TermsFormModal> {
  late final _title = TextEditingController(text: widget.record?.title);
  late final _terms = RichTextController(html: widget.record?.termsText ?? '');
  late final _options = TermsOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  late List<ErpOption> _suppliers = [...?widget.record?.suppliers];
  late bool _active = widget.record?.isActive ?? true;

  bool get _isEditing => widget.record != null;

  @override
  void initState() {
    super.initState();
    _options.suppliers.load();
  }

  @override
  void dispose() {
    _title.dispose();
    _terms.dispose();
    _supplierSearch.dispose();
    _options.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    // The web's refusals, in its words.
    if (_title.text.trim().isEmpty) {
      return Future.value(_refuse('Title is required.'));
    }
    if (_terms.isBlank) {
      return Future.value(_refuse('Terms and Conditions text is required.'));
    }
    return widget.onSave(
      TermsDraft(
        title: _title.text,
        // What was not edited goes back as it came.
        termsText: _terms.htmlForSaving,
        supplierIds: [for (final supplier in _suppliers) supplier.id],
        isActive: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ErpFormSheet(
      icon: Icons.gavel_rounded,
      title: _isEditing
          ? 'Edit Terms & Conditions'
          : 'Create Terms & Conditions',
      submitLabel: _isEditing ? 'Save Changes' : 'Create Template',
      confirmSaveOf: _isEditing ? 'terms & conditions template' : null,
      onSubmit: _submit,
      children: [
        CustomTextFormField(
          label: 'Title',
          hint: 'e.g. Standard Purchase Terms',
          controller: _title,
          isRequired: true,
        ),
        RichTextEditor(
          controller: _terms,
          label: 'Terms & Conditions Text',
          hint:
              'All purchase orders are subject to the following terms and '
              'conditions...',
          isRequired: true,
          minLines: 10,
        ),
        if (_isEditing)
          Text(
            'Changes apply to purchase orders made from now on. An order '
            'already made keeps its own copy of the text.',
            style: theme.textTheme.labelLarge,
          ),
        ListenableBuilder(
          listenable: _options,
          builder: (context, _) {
            final suppliers = _options.suppliers;
            return MultiSelectSearchableDropdown<ErpOption>(
              label: 'Suppliers',
              icon: Icons.storefront_outlined,
              hint: 'Every supplier',
              searchHint: 'Search suppliers by name',
              options: suppliers.items,
              selectedItems: _suppliers,
              idOf: (supplier) => supplier.id,
              chipLabel: (supplier) => supplier.label,
              searchController: _supplierSearch,
              hasMore: suppliers.hasMore,
              isLoadingMore: suppliers.isLoadingMore,
              onLoadMore: suppliers.loadMore,
              onChanged: (selected) => setState(() => _suppliers = selected),
              optionBuilder: (context, supplier, selected) =>
                  Text(supplier.label, style: theme.textTheme.bodySmall),
            );
          },
        ),
        Text(
          'Leave empty for a template that applies to every supplier.',
          style: theme.textTheme.labelLarge,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text('Active Status', style: theme.textTheme.bodySmall),
          value: _active,
          onChanged: (value) => setState(() => _active = value),
        ),
      ],
    );
  }
}
