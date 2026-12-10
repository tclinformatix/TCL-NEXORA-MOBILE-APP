import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_request_models.dart';
import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../providers/assetManagementProviders/asset_request_list_provider.dart';
import '../../../providers/assetManagementProviders/asset_setup_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField, requisitionApiDate;
import '../utils/asset_setup_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// Shows the new request form for [companyId] and creates what it sends.
/// Returns the new request's id, or null when nothing was made.
Future<String?> showAssetRequestCreate(
  BuildContext context, {
  required String companyId,
  Map<String, String> requestTypes = assetRequestTypeNames,
  Map<String, String> durationTypes = assetDurationTypeNames,
}) async {
  final repository = context.read<AssetRequestRepository>();
  String? created;
  await showAssetSheet<void>(
    context,
    AssetRequestFormModal(
      repository: repository,
      companyId: companyId,
      requestTypes: requestTypes,
      durationTypes: durationTypes,
      onSave: (data) async {
        try {
          created = await repository.createRequest(data);
          CustomToast.showToast(
            'Asset request created',
            type: ToastType.success,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            assetErrorText(e, 'Failed to create the asset request'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Writes a new request, or edits [record], whose sub category stays.
class AssetRequestFormModal extends StatefulWidget {
  final AssetRequestRepository repository;
  final String companyId;
  final AssetRequestRecord? record;
  final Map<String, String> requestTypes;
  final Map<String, String> durationTypes;

  /// Gets a whole new request, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetRequestFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    this.requestTypes = assetRequestTypeNames,
    this.durationTypes = assetDurationTypeNames,
    required this.onSave,
  });

  @override
  State<AssetRequestFormModal> createState() => _AssetRequestFormModalState();
}

class _AssetRequestFormModalState extends State<AssetRequestFormModal> {
  late final AssetRequestOptions _options = AssetRequestOptions(
    widget.repository,
    AssetRequestScope.mine,
    companyId: widget.companyId,
  );

  late final _categorySearch = DebouncedSearchController(
    (q) => _options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _options.subCategories.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _options.projects.search(q),
  );

  AssetRequestRecord? get _record => widget.record;

  late String _type = _record?.requestType ?? 'PROJECT';
  late String _duration = _record?.durationType ?? 'PERMANENT';
  late String? _projectId = _record?.projectId;
  late String? _requiredDate = _record?.requiredDate;
  String? _categoryId;
  String? _subCategoryId;

  late final _quantity = TextEditingController(
    text: '${_record?.quantity ?? 1}',
  );
  late final _months = TextEditingController(
    text: _record?.durationMonths?.toString(),
  );
  late final _description = TextEditingController(text: _record?.description);
  late final _justification = TextEditingController(
    text: _record?.justification,
  );

  @override
  void initState() {
    super.initState();
    _options.projects.load();
    if (_record == null) _options.categories.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    _projectSearch.dispose();
    _quantity.dispose();
    _months.dispose();
    _description.dispose();
    _justification.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    final forProject = _type == 'PROJECT';
    final temporary = _duration == 'TEMPORARY';
    if (forProject && _projectId == null) return _refuse('Select a project');
    if (record == null && _categoryId == null) {
      return _refuse('Select a category');
    }
    if (record == null && _subCategoryId == null) {
      return _refuse('Select a sub category');
    }
    final quantity = int.tryParse(_quantity.text.trim()) ?? 0;
    if (quantity < 1) return _refuse('Quantity must be at least 1');
    final date = _requiredDate;
    if (date == null) return _refuse('Select the date it is needed by');
    // A date already on the request may have passed since.
    if (date != record?.requiredDate &&
        date.compareTo(requisitionApiDate(DateTime.now())) < 0) {
      return _refuse('The required date cannot be in the past');
    }
    final months = int.tryParse(_months.text.trim()) ?? 0;
    if (temporary && months < 1) return _refuse('Enter how many months');
    final description = _description.text.trim();
    if (description.isEmpty) return _refuse('Enter a description');
    final justification = _justification.text.trim();
    if (justification.isEmpty) return _refuse('Enter a justification');

    if (record == null) {
      return widget.onSave({
        'company': widget.companyId,
        'request_type': _type,
        if (forProject) 'project': _projectId,
        'sub_category': _subCategoryId,
        'quantity': quantity,
        'required_date': date,
        'duration_type': _duration,
        'duration_months': temporary ? months : null,
        'description': description,
        'justification': justification,
      });
    }

    final project = forProject ? _projectId : null;
    final duration = temporary ? months : null;
    final changes = <String, dynamic>{
      if (_type != record.requestType) 'request_type': _type,
      if (project != record.projectId) 'project': project,
      if (quantity != record.quantity) 'quantity': quantity,
      if (date != record.requiredDate) 'required_date': date,
      if (_duration != record.durationType) 'duration_type': _duration,
      if (duration != record.durationMonths) 'duration_months': duration,
      if (description != record.description) 'description': description,
      if (justification != record.justification) 'justification': justification,
    };
    if (changes.isEmpty) return _refuse('Nothing has changed');
    return widget.onSave(changes);
  }

  Widget _number(String label, TextEditingController controller) =>
      CustomTextFormField(
        label: label,
        controller: controller,
        isRequired: true,
        textInputType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLines: 1,
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final projectId = record?.projectId;
      return AssetFormSheet(
        icon: record == null ? Icons.add_box_outlined : Icons.edit_rounded,
        title: record == null ? 'New Asset Request' : 'Edit Asset Request',
        submitLabel: record == null ? 'Create Request' : 'Save Changes',
        onSubmit: _submit,
        children: [
          AssetChoiceField(
            label: 'Request Type',
            hint: 'Select a type',
            isRequired: true,
            choices: widget.requestTypes,
            value: _type,
            // It is always one or the other.
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          if (_type == 'PROJECT')
            AssetPickerField(
              picker: _options.projects,
              search: _projectSearch,
              label: 'Project',
              hint: 'Select a project',
              isRequired: true,
              selectedId: _projectId,
              known: projectId == null
                  ? null
                  : AssetOption(
                      id: projectId,
                      label: record?.projectName ?? projectId,
                    ),
              onChanged: (id) => setState(() => _projectId = id),
            ),
          if (record == null) ...[
            AssetPickerField(
              picker: _options.categories,
              search: _categorySearch,
              label: 'Category',
              hint: 'Select a category',
              isRequired: true,
              selectedId: _categoryId,
              onChanged: (id) {
                _subCategorySearch.clear();
                _options.useCategory(id);
                setState(() {
                  _categoryId = id;
                  _subCategoryId = null;
                });
              },
            ),
            AssetPickerField(
              picker: _options.subCategories,
              search: _subCategorySearch,
              label: 'Sub Category',
              hint: 'Select a sub category',
              isRequired: true,
              enabled: _categoryId != null,
              disabledHint: _categoryId == null
                  ? 'Select a category first'
                  : null,
              selectedId: _subCategoryId,
              onChanged: (id) => setState(() => _subCategoryId = id),
            ),
          ],
          _number('Quantity', _quantity),
          RequisitionDateField(
            label: 'Required By',
            isRequired: true,
            value: _requiredDate,
            firstDate: DateTime.now(),
            onChanged: (v) => setState(() => _requiredDate = v),
          ),
          AssetChoiceField(
            label: 'Duration',
            hint: 'Select a duration',
            isRequired: true,
            choices: widget.durationTypes,
            value: _duration,
            onChanged: (v) => setState(() => _duration = v ?? _duration),
          ),
          if (_duration == 'TEMPORARY') _number('Months', _months),
          CustomTextFormField(
            label: 'Description',
            hint: 'What is needed',
            controller: _description,
            isRequired: true,
            minLines: 2,
            maxLines: 4,
          ),
          CustomTextFormField(
            label: 'Justification',
            hint: 'Why it is needed',
            controller: _justification,
            isRequired: true,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );
}

/// Gives an approved request one of the free assets of its sub category.
class AssetAssignModal extends StatefulWidget {
  final AssetRequestRepository repository;
  final AssetRequestRecord record;
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetAssignModal({
    super.key,
    required this.repository,
    required this.record,
    required this.onSave,
  });

  @override
  State<AssetAssignModal> createState() => _AssetAssignModalState();
}

class _AssetAssignModalState extends State<AssetAssignModal> {
  late final AssetRequestOptions _options =
      AssetRequestOptions(
          widget.repository,
          AssetRequestScope.all,
          companyId: widget.record.companyId,
        )
        ..categoryId = widget.record.categoryId
        ..subCategoryId = widget.record.subCategoryId;

  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );
  late final _locationSearch = DebouncedSearchController(
    (q) => _options.locations.search(q),
  );

  String? _assetId;
  String? _locationId;
  String? _until;
  final _condition = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _options.assets.load();
    _options.locations.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _locationSearch.dispose();
    _condition.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    if (_assetId == null) return _refuse('Select an asset');
    if (_locationId == null) return _refuse('Select a location');
    return widget.onSave({
      'asset': _assetId,
      'location': _locationId,
      'assigned_to': ?_until,
      if (_condition.text.trim().isNotEmpty)
        'condition': _condition.text.trim(),
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => AssetFormSheet(
      icon: Icons.assignment_ind_outlined,
      title: 'Assign Asset',
      submitLabel: 'Assign Asset',
      onSubmit: _submit,
      children: [
        AssetPickerField(
          picker: _options.assets,
          search: _assetSearch,
          label: 'Asset',
          hint: 'Select a free asset',
          isRequired: true,
          selectedId: _assetId,
          onChanged: (id) => setState(() => _assetId = id),
        ),
        AssetPickerField(
          picker: _options.locations,
          search: _locationSearch,
          label: 'Location',
          hint: 'Select a location',
          isRequired: true,
          selectedId: _locationId,
          onChanged: (id) => setState(() => _locationId = id),
        ),
        RequisitionDateField(
          label: 'Assigned Until',
          value: _until,
          firstDate: DateTime.now(),
          onChanged: (v) => setState(() => _until = v),
        ),
        CustomTextFormField(
          label: 'Condition',
          hint: 'The state it is handed over in',
          controller: _condition,
          maxLines: 2,
          minLines: 1,
        ),
        CustomTextFormField(
          label: 'Notes',
          controller: _notes,
          minLines: 2,
          maxLines: 4,
        ),
      ],
    ),
  );
}
