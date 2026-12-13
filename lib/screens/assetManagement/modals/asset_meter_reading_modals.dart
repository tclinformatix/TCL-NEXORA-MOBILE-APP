import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_meter_reading_models.dart';
import '../../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../../repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import '../../../utils/api_endpoints.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../utils/asset_log_form.dart';
import '../utils/asset_setup_widgets.dart';

/// Shows the new reading form and creates what it sends. Returns the new
/// reading's id, or null when nothing was made.
Future<String?> showAssetMeterReadingCreate(
  BuildContext context, {
  required String companyId,
  required Map<String, String> meterTypes,
}) {
  final repository = context.read<AssetMeterReadingRepository>();
  return showAssetLogCreate(
    context,
    noun: 'meter reading',
    create: repository.createMeterReading,
    form: (onSave) => AssetMeterReadingFormModal(
      repository: repository,
      companyId: companyId,
      meterTypes: meterTypes,
      onSave: onSave,
    ),
  );
}

/// Records a reading, or edits [record], whose asset stays.
class AssetMeterReadingFormModal extends StatefulWidget {
  final AssetMeterReadingRepository repository;
  final String companyId;
  final Map<String, String> meterTypes;
  final MeterReadingRecord? record;

  /// Gets a whole new reading, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetMeterReadingFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.meterTypes,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetMeterReadingFormModal> createState() =>
      _AssetMeterReadingFormModalState();
}

class _AssetMeterReadingFormModalState
    extends State<AssetMeterReadingFormModal> {
  late final AssetLogOptions _options = AssetLogOptions(
    widget.repository,
    ApiEndpoints.assetMeterReadingUtils,
    companyId: widget.companyId,
  );
  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );

  MeterReadingRecord? get _record => widget.record;

  String? _assetId;
  late String _meterType = _record?.meterType.isNotEmpty == true
      ? _record!.meterType
      : 'HOUR_METER';
  late final _value = TextEditingController(
    text: _record?.value == null ? '' : assetLogDecimal(_record!.value!),
  );
  late final _note = TextEditingController(text: _record?.sourceNote);

  @override
  void initState() {
    super.initState();
    if (_record == null) _options.assets.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _value.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    if (record == null && _assetId == null) {
      return assetLogRefuse('Select an asset');
    }
    final value = assetLogNumber(_value.text);
    if (value == null) return assetLogRefuse('Enter the reading value');
    final note = _note.text.trim();

    if (record == null) {
      return widget.onSave({
        'asset': _assetId,
        'meter_type': _meterType,
        'reading_value': value,
        'source_note': note,
      });
    }
    final changes = <String, dynamic>{
      if (_meterType != record.meterType) 'meter_type': _meterType,
      if (value != record.value) 'reading_value': value,
      if (note != record.sourceNote) 'source_note': note,
    };
    if (changes.isEmpty) return assetLogRefuse('Nothing has changed');
    return widget.onSave(changes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final types = widget.meterTypes.isEmpty
          ? assetMeterTypeNames
          : widget.meterTypes;
      return AssetFormSheet(
        icon: record == null ? Icons.speed_rounded : Icons.edit_rounded,
        title: record == null ? 'New Meter Reading' : 'Edit Meter Reading',
        submitLabel: record == null ? 'Record Reading' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (record != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text('${record.assetName} (${record.assetCode})'),
              subtitle: const Text('The asset being read'),
            )
          else
            AssetPickerField(
              picker: _options.assets,
              search: _assetSearch,
              label: 'Asset',
              hint: 'Select the asset',
              isRequired: true,
              selectedId: _assetId,
              onChanged: (id) => setState(() => _assetId = id),
            ),
          AssetChoiceField(
            label: 'Meter Type',
            hint: 'Select the meter type',
            isRequired: true,
            choices: types,
            value: _meterType,
            onChanged: (v) => setState(() => _meterType = v ?? _meterType),
          ),
          assetLogNumberField(
            label: 'Reading Value',
            hint: 'What the meter shows',
            controller: _value,
            isRequired: true,
          ),
          CustomTextFormField(
            label: 'Source Note',
            hint: 'Where the reading came from',
            controller: _note,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      );
    },
  );
}
