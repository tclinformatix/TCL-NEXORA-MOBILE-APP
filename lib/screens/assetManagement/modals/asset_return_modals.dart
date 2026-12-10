import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_return_models.dart';
import '../../../providers/assetManagementProviders/asset_return_list_provider.dart';
import '../../../providers/assetManagementProviders/asset_setup_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/asset_setup_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// An assignment already chosen for a return, and what to call it.
typedef AssetReturnTarget = ({String assignmentId, String label});

/// Shows the new return request form and creates what it sends. With a
/// [target] the asset is already chosen; otherwise it is picked from
/// [companyId]'s. Returns the new request's id, or null when nothing was made.
Future<String?> showAssetReturnCreate(
  BuildContext context, {
  required String companyId,
  AssetReturnTarget? target,
}) async {
  final repository = context.read<AssetReturnRepository>();
  String? created;
  await showAssetSheet<void>(
    context,
    AssetReturnFormModal(
      repository: repository,
      companyId: companyId,
      target: target,
      onSave: (data) async {
        try {
          created = await repository.createReturn(data);
          CustomToast.showToast('Return request sent', type: ToastType.success);
          return true;
        } catch (e) {
          CustomToast.showToast(
            assetErrorText(e, 'Failed to send the return request'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Asks to give an asset back, or edits [record], whose asset stays.
class AssetReturnFormModal extends StatefulWidget {
  final AssetReturnRepository repository;
  final String companyId;
  final AssetReturnRecord? record;
  final AssetReturnTarget? target;

  /// Gets a whole new request, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetReturnFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    this.target,
    required this.onSave,
  });

  @override
  State<AssetReturnFormModal> createState() => _AssetReturnFormModalState();
}

class _AssetReturnFormModalState extends State<AssetReturnFormModal> {
  late final AssetReturnOptions _options = AssetReturnOptions(
    widget.repository,
    AssetReturnScope.mine,
    companyId: widget.companyId,
  );

  late final _categorySearch = DebouncedSearchController(
    (q) => _options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _options.subCategories.search(q),
  );
  late final _assignmentSearch = DebouncedSearchController(
    (q) => _options.assignments.search(q),
  );

  AssetReturnRecord? get _record => widget.record;

  /// Whether the form has to ask which asset.
  bool get _choosesAsset => _record == null && widget.target == null;

  late String? _assignmentId = widget.target?.assignmentId;
  late final _reason = TextEditingController(text: _record?.reason);
  late final _condition = TextEditingController(text: _record?.condition);

  @override
  void initState() {
    super.initState();
    if (_choosesAsset) _options.categories.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    _assignmentSearch.dispose();
    _reason.dispose();
    _condition.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    if (_choosesAsset) {
      if (_options.categoryId == null) return _refuse('Select a category');
      if (_options.subCategoryId == null) {
        return _refuse('Select a sub category');
      }
      if (_assignmentId == null) return _refuse('Select the asset to return');
    }
    final reason = _reason.text.trim();
    if (reason.isEmpty) return _refuse('Enter a reason');
    final condition = _condition.text.trim();
    if (condition.isEmpty) return _refuse('Describe its condition');

    if (record == null) {
      return widget.onSave({
        'assignment': _assignmentId,
        'reason': reason,
        'condition': condition,
      });
    }

    final changes = <String, dynamic>{
      if (reason != record.reason) 'reason': reason,
      if (condition != record.condition) 'condition': condition,
    };
    if (changes.isEmpty) return _refuse('Nothing has changed');
    return widget.onSave(changes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final target = widget.target;
      final asset = record != null
          ? '${record.assetName} (${record.assetCode})'
          : target?.label;
      return AssetFormSheet(
        icon: record == null
            ? Icons.assignment_return_outlined
            : Icons.edit_rounded,
        title: record == null ? 'Return Asset' : 'Edit Return Request',
        submitLabel: record == null ? 'Send Request' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (asset != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(asset),
              subtitle: const Text('The asset being returned'),
            ),
          if (_choosesAsset) ...[
            AssetPickerField(
              picker: _options.categories,
              search: _categorySearch,
              label: 'Category',
              hint: 'Select a category',
              isRequired: true,
              selectedId: _options.categoryId,
              onChanged: (id) {
                _subCategorySearch.clear();
                _assignmentSearch.clear();
                _options.useCategory(id);
                setState(() => _assignmentId = null);
              },
            ),
            AssetPickerField(
              picker: _options.subCategories,
              search: _subCategorySearch,
              label: 'Sub Category',
              hint: 'Select a sub category',
              isRequired: true,
              enabled: _options.categoryId != null,
              disabledHint: _options.categoryId == null
                  ? 'Select a category first'
                  : null,
              selectedId: _options.subCategoryId,
              onChanged: (id) {
                _assignmentSearch.clear();
                _options.useSubCategory(id);
                setState(() => _assignmentId = null);
              },
            ),
            AssetPickerField(
              picker: _options.assignments,
              search: _assignmentSearch,
              label: 'Asset',
              hint: 'Select the asset',
              isRequired: true,
              enabled: _options.subCategoryId != null,
              disabledHint: _options.subCategoryId == null
                  ? 'Select a sub category first'
                  : null,
              selectedId: _assignmentId,
              onChanged: (id) => setState(() => _assignmentId = id),
            ),
          ],
          CustomTextFormField(
            label: 'Reason',
            hint: 'Why it is being returned',
            controller: _reason,
            isRequired: true,
            minLines: 2,
            maxLines: 4,
          ),
          CustomTextFormField(
            label: 'Condition',
            hint: 'The state it is in',
            controller: _condition,
            isRequired: true,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );
}
