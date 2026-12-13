import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../models/assetManagement/asset_work_log_models.dart';
import '../../../providers/assetManagementProviders/asset_work_log_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_work_log_repository.dart';
import '../../../utils/api_endpoints.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import '../utils/asset_log_form.dart';
import '../utils/asset_setup_widgets.dart';

/// Shows the new work log form and creates what it sends. Returns the new
/// log's id, or null when nothing was made.
Future<String?> showAssetWorkLogCreate(
  BuildContext context, {
  required String companyId,
}) {
  final repository = context.read<AssetWorkLogRepository>();
  return showAssetLogCreate(
    context,
    noun: 'work log',
    create: repository.createWorkLog,
    form: (onSave) => AssetWorkLogFormModal(
      repository: repository,
      companyId: companyId,
      onSave: onSave,
    ),
  );
}

/// Records a day's work, or edits [record], whose asset stays. A day is booked
/// against one of the asset's meter readings and fuel logs, so those are asked
/// for once the asset is known. Without a [companyId] they cannot be listed,
/// and an edit keeps the ones the record has.
class AssetWorkLogFormModal extends StatefulWidget {
  final AssetWorkLogRepository repository;
  final String companyId;
  final WorkLogRecord? record;

  /// Gets a whole new log, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetWorkLogFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetWorkLogFormModal> createState() => _AssetWorkLogFormModalState();
}

class _AssetWorkLogFormModalState extends State<AssetWorkLogFormModal> {
  late final AssetWorkLogOptions _options = AssetWorkLogOptions(
    widget.repository,
    ApiEndpoints.assetWorkLogUtils,
    companyId: widget.companyId,
  );
  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _options.projects.search(q),
  );
  late final _costCenterSearch = DebouncedSearchController(
    (q) => _options.costCenters.search(q),
  );
  late final _operatorSearch = DebouncedSearchController(
    (q) => _options.operators.search(q),
  );

  WorkLogRecord? get _record => widget.record;
  bool get _canListReadings => widget.companyId.isNotEmpty;

  String? _assetId;
  late String? _meterId = _record?.meterReadingId;
  late String? _fuelId = _record?.fuelLogId;
  late String? _date = _record?.workDate;
  late TimeOfDay? _start = assetLogParseTime(_record?.startTime);
  late TimeOfDay? _end = assetLogParseTime(_record?.endTime);
  late String? _projectId = _record?.projectId;
  late String? _costCenterId = _record?.costCenterId;
  late String? _operatorId = _record?.operatorId;

  Map<String, String> _meters = const {};
  Map<String, String> _fuels = const {};
  bool _loadingReadings = false;

  late final _startMeter = TextEditingController(
    text: _number(_record?.startMeter),
  );
  late final _endMeter = TextEditingController(
    text: _number(_record?.endMeter),
  );
  late final _description = TextEditingController(text: _record?.description);
  late final _remarks = TextEditingController(text: _record?.remarks);

  static String _number(double? value) =>
      value == null ? '' : assetLogDecimal(value);

  @override
  void initState() {
    super.initState();
    if (_canListReadings) {
      _options.load();
      final asset = _record?.assetId;
      if (asset != null && asset.isNotEmpty) _loadReadings(asset);
    }
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _projectSearch.dispose();
    _costCenterSearch.dispose();
    _operatorSearch.dispose();
    _startMeter.dispose();
    _endMeter.dispose();
    _description.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _loadReadings(String assetId) async {
    setState(() => _loadingReadings = true);
    try {
      final readings = await widget.repository.fetchReadings(
        companyId: widget.companyId,
        assetId: assetId,
      );
      if (!mounted || assetId != (_assetId ?? _record?.assetId)) return;
      setState(() {
        _meters = {for (final r in readings.meters) r.id: r.label};
        _fuels = {for (final r in readings.fuels) r.id: r.label};
      });
    } catch (_) {
      // The pickers then offer nothing, and the form says so on submit.
    } finally {
      if (mounted) setState(() => _loadingReadings = false);
    }
  }

  void _pickAsset(String? id) {
    setState(() {
      _assetId = id;
      _meterId = null;
      _fuelId = null;
      _meters = const {};
      _fuels = const {};
    });
    if (id != null) _loadReadings(id);
  }

  Future<bool> _submit() async {
    final record = _record;
    if (record == null && _assetId == null) {
      return assetLogRefuse('Select an asset');
    }
    if (_meterId == null) {
      return assetLogRefuse(
        'Select the meter reading. Record one first if the asset has none',
      );
    }
    if (_fuelId == null) {
      return assetLogRefuse(
        'Select the fuel log. Record one first if the asset has none',
      );
    }
    final date = _date;
    if (date == null) return assetLogRefuse('Select the work date');
    final start = _start;
    if (start == null) return assetLogRefuse('Select the start time');
    final end = _end;
    if (end == null) return assetLogRefuse('Select the end time');
    final startMeter = assetLogNumber(_startMeter.text);
    if (startMeter == null) return assetLogRefuse('Enter the start meter');
    final endMeter = assetLogNumber(_endMeter.text);
    if (endMeter == null) return assetLogRefuse('Enter the end meter');
    final description = _description.text.trim();
    if (description.isEmpty) return assetLogRefuse('Describe the work done');

    final data = <String, dynamic>{
      'asset_meter_reading': _meterId,
      'asset_fuel_reading': _fuelId,
      'work_date': date,
      'start_time': assetLogFormatTime(start),
      'end_time': assetLogFormatTime(end),
      'start_meter': startMeter,
      'end_meter': endMeter,
      'project': _projectId,
      'cost_center': _costCenterId,
      'operator': _operatorId,
      'work_description': description,
      'remarks': _remarks.text.trim(),
    };
    if (record == null) return widget.onSave({'asset': _assetId, ...data});

    String? time(String? value) {
      final parsed = assetLogParseTime(value);
      return parsed == null ? null : assetLogFormatTime(parsed);
    }

    final before = {
      'asset_meter_reading': record.meterReadingId,
      'asset_fuel_reading': record.fuelLogId,
      'work_date': record.workDate,
      'start_time': time(record.startTime),
      'end_time': time(record.endTime),
      'start_meter': record.startMeter,
      'end_meter': record.endMeter,
      'project': record.projectId,
      'cost_center': record.costCenterId,
      'operator': record.operatorId,
      'work_description': record.description,
      'remarks': record.remarks,
    };
    final changes = {
      for (final entry in data.entries)
        if (entry.value != before[entry.key]) entry.key: entry.value,
    };
    if (changes.isEmpty) return assetLogRefuse('Nothing has changed');
    return widget.onSave(changes);
  }

  Widget _reading({
    required String label,
    required Map<String, String> choices,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    if (!_canListReadings) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.link_rounded),
        title: Text(value == null ? '—' : '#$value'),
        subtitle: Text(label),
      );
    }
    final record = _record;
    final waiting = _assetId == null && record == null;
    return AssetChoiceField(
      label: label,
      hint: waiting
          ? 'Select the asset first'
          : _loadingReadings
          ? 'Loading...'
          : choices.isEmpty
          ? 'None recorded for this asset'
          : 'Select one',
      isRequired: true,
      choices: choices,
      value: choices.containsKey(value) ? value : null,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final start = _start;
      final end = _end;
      return AssetFormSheet(
        icon: record == null ? Icons.construction_rounded : Icons.edit_rounded,
        title: record == null ? 'New Work Log' : 'Edit Work Log',
        submitLabel: record == null ? 'Record Work' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (record != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text('${record.assetName} (${record.assetCode})'),
              subtitle: const Text('The asset that worked'),
            )
          else
            AssetPickerField(
              picker: _options.assets,
              search: _assetSearch,
              label: 'Asset',
              hint: 'Select the asset',
              isRequired: true,
              selectedId: _assetId,
              onChanged: _pickAsset,
            ),
          _reading(
            label: 'Meter Reading',
            choices: _meters,
            value: _meterId,
            onChanged: (v) => setState(() => _meterId = v),
          ),
          _reading(
            label: 'Fuel Log',
            choices: _fuels,
            value: _fuelId,
            onChanged: (v) => setState(() => _fuelId = v),
          ),
          RequisitionDateField(
            label: 'Work Date',
            isRequired: true,
            value: _date,
            onChanged: (v) => setState(() => _date = v),
          ),
          AssetTimeField(
            label: 'Start Time',
            isRequired: true,
            value: start,
            onChanged: (v) => setState(() => _start = v),
          ),
          AssetTimeField(
            label: 'End Time',
            isRequired: true,
            value: end,
            onChanged: (v) => setState(() => _end = v),
          ),
          if (start != null && end != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.timer_outlined),
              title: Text(assetQuantity(assetLogHoursBetween(start, end))),
              subtitle: const Text('Run hours'),
            ),
          assetLogNumberField(
            label: 'Start Meter',
            controller: _startMeter,
            isRequired: true,
          ),
          assetLogNumberField(
            label: 'End Meter',
            controller: _endMeter,
            isRequired: true,
          ),
          if (_canListReadings) ...[
            AssetPickerField(
              picker: _options.projects,
              search: _projectSearch,
              label: 'Project',
              hint: 'Select the project',
              selectedId: _projectId,
              known: _known(_projectId, record?.projectName),
              onChanged: (id) => setState(() => _projectId = id),
            ),
            AssetPickerField(
              picker: _options.costCenters,
              search: _costCenterSearch,
              label: 'Cost Center',
              hint: 'Select the cost center',
              selectedId: _costCenterId,
              known: _known(_costCenterId, record?.costCenterName),
              onChanged: (id) => setState(() => _costCenterId = id),
            ),
            AssetPickerField(
              picker: _options.operators,
              search: _operatorSearch,
              label: 'Operator',
              hint: 'Select the operator',
              selectedId: _operatorId,
              known: _known(_operatorId, record?.operatorName),
              onChanged: (id) => setState(() => _operatorId = id),
            ),
          ],
          CustomTextFormField(
            label: 'Work Description',
            hint: 'What was done',
            controller: _description,
            isRequired: true,
            minLines: 2,
            maxLines: 4,
          ),
          CustomTextFormField(
            label: 'Remarks',
            controller: _remarks,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );

  AssetOption? _known(String? id, String? name) =>
      id == null ? null : AssetOption(id: id, label: name ?? id);
}
