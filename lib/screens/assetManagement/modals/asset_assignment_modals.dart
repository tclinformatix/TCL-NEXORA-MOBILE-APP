import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_assignment_models.dart';
import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../providers/assetManagementProviders/asset_assignment_list_provider.dart';
import '../../../providers/assetManagementProviders/asset_setup_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import '../utils/asset_setup_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// Shows the new assignment form for [companyId] and creates what it sends.
/// Returns the new assignment's id, or null when nothing was made.
Future<String?> showAssetAssignmentCreate(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<AssetAssignmentRepository>();
  String? created;
  await showAssetSheet<void>(
    context,
    AssetAssignmentFormModal(
      repository: repository,
      companyId: companyId,
      onSave: (data) async {
        try {
          created = await repository.createAssignment(data);
          CustomToast.showToast('Asset assigned', type: ToastType.success);
          return true;
        } catch (e) {
          CustomToast.showToast(
            assetErrorText(e, 'Failed to assign the asset'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Hands a free asset to an employee, or edits [record], whose asset and
/// operator stay.
class AssetAssignmentFormModal extends StatefulWidget {
  final AssetAssignmentRepository repository;
  final String companyId;
  final AssetAssignmentRecord? record;

  /// Gets a whole new assignment, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetAssignmentFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetAssignmentFormModal> createState() =>
      _AssetAssignmentFormModalState();
}

class _AssetAssignmentFormModalState extends State<AssetAssignmentFormModal> {
  late final AssetAssignmentOptions _options = AssetAssignmentOptions(
    widget.repository,
    companyId: widget.companyId,
  );

  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );
  late final _employeeSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );
  late final _locationSearch = DebouncedSearchController(
    (q) => _options.locations.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _options.projects.search(q),
  );

  AssetAssignmentRecord? get _record => widget.record;

  /// The date part of a value that may carry a time.
  static String? _day(String? value) =>
      value == null || value.length < 10 ? value : value.substring(0, 10);

  String? _assetId;
  String? _operatorId;

  /// Null keeps the record's location, whose id the server does not send.
  String? _locationId;
  late String? _projectId = _record?.projectCode;
  late String? _from = _day(_record?.assignedFrom);
  late String? _until = _day(_record?.assignedTo);
  late final _condition = TextEditingController(text: _record?.condition);
  late final _notes = TextEditingController(text: _record?.notes);

  @override
  void initState() {
    super.initState();
    if (_record == null) {
      _options.assets.load();
      _options.employees.load();
    }
    _options.locations.load();
    _options.projects.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _employeeSearch.dispose();
    _locationSearch.dispose();
    _projectSearch.dispose();
    _condition.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    final condition = _condition.text.trim();
    final notes = _notes.text.trim();
    final until = _until;

    if (record == null) {
      if (_assetId == null) return _refuse('Select an asset');
      if (_operatorId == null) return _refuse('Select an operator');
      return widget.onSave({
        'asset': _assetId,
        'operator': _operatorId,
        'location': ?_locationId,
        'project': ?_projectId,
        'assigned_to': ?until,
        if (condition.isNotEmpty) 'condition': condition,
        if (notes.isNotEmpty) 'notes': notes,
      });
    }

    final from = _from;
    if (from == null) return _refuse('Select when it was assigned');
    if (until != null && until.compareTo(from) < 0) {
      return _refuse('It cannot end before it starts');
    }
    final changes = <String, dynamic>{
      if (from != _day(record.assignedFrom)) 'assigned_from': from,
      if (until != _day(record.assignedTo)) 'assigned_to': until,
      'location': ?_locationId,
      if (_projectId != record.projectCode) 'project': _projectId,
      if (condition != record.condition) 'condition': condition,
      if (notes != record.notes) 'notes': notes,
    };
    if (changes.isEmpty) return _refuse('Nothing has changed');
    return widget.onSave(changes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final projectCode = record?.projectCode;
      return AssetFormSheet(
        icon: record == null
            ? Icons.assignment_ind_outlined
            : Icons.edit_rounded,
        title: record == null ? 'New Assignment' : 'Edit Assignment',
        submitLabel: record == null ? 'Assign Asset' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (record == null) ...[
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
              picker: _options.employees,
              search: _employeeSearch,
              label: 'Operator',
              hint: 'Select an employee',
              isRequired: true,
              selectedId: _operatorId,
              onChanged: (id) => setState(() => _operatorId = id),
            ),
          ] else
            RequisitionDateField(
              label: 'Assigned From',
              isRequired: true,
              value: _from,
              onChanged: (v) => setState(() => _from = v),
            ),
          RequisitionDateField(
            label: 'Assigned Until',
            value: _until,
            firstDate: record == null ? DateTime.now() : null,
            onChanged: (v) => setState(() => _until = v),
          ),
          AssetPickerField(
            picker: _options.locations,
            search: _locationSearch,
            label: 'Location',
            hint: record?.locationName ?? 'Select a location',
            selectedId: _locationId,
            onChanged: (id) => setState(() => _locationId = id),
          ),
          AssetPickerField(
            picker: _options.projects,
            search: _projectSearch,
            label: 'Project',
            hint: 'Select a project',
            selectedId: _projectId,
            known: projectCode == null
                ? null
                : AssetOption(
                    id: projectCode,
                    label: record?.projectName ?? projectCode,
                  ),
            onChanged: (id) => setState(() => _projectId = id),
          ),
          CustomTextFormField(
            label: 'Condition',
            hint: 'The state it is handed over in',
            controller: _condition,
            minLines: 1,
            maxLines: 2,
          ),
          CustomTextFormField(
            label: 'Notes',
            controller: _notes,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );
}
