import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_fuel_log_models.dart';
import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../providers/assetManagementProviders/asset_fuel_log_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import '../../../utils/api_endpoints.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import '../utils/asset_log_form.dart';
import '../utils/asset_setup_widgets.dart';

/// Shows the new fuel log form and creates what it sends. Returns the new
/// log's id, or null when nothing was made.
Future<String?> showAssetFuelLogCreate(
  BuildContext context, {
  required String companyId,
  required AssetSetupStatic choices,
}) {
  final repository = context.read<AssetFuelLogRepository>();
  return showAssetLogCreate(
    context,
    noun: 'fuel log',
    create: repository.createFuelLog,
    form: (onSave) => AssetFuelLogFormModal(
      repository: repository,
      companyId: companyId,
      fuelTypes: choices.fuelTypes,
      fuelUnits: choices.fuelUnits,
      onSave: onSave,
    ),
  );
}

/// Records fuel put into an asset, or edits [record], whose asset stays.
class AssetFuelLogFormModal extends StatefulWidget {
  final AssetFuelLogRepository repository;
  final String companyId;
  final Map<String, String> fuelTypes;
  final Map<String, String> fuelUnits;
  final FuelLogRecord? record;

  /// Gets a whole new log, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetFuelLogFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.fuelTypes,
    required this.fuelUnits,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetFuelLogFormModal> createState() => _AssetFuelLogFormModalState();
}

class _AssetFuelLogFormModalState extends State<AssetFuelLogFormModal> {
  late final AssetFuelLogOptions _options = AssetFuelLogOptions(
    widget.repository,
    ApiEndpoints.assetFuelLogUtils,
    companyId: widget.companyId,
  );
  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );

  FuelLogRecord? get _record => widget.record;

  String? _assetId;
  late String? _supplierId = _record?.supplierId;
  late String? _date = _record?.fuelDate;
  late String _fuelType = _record?.fuelType.isNotEmpty == true
      ? _record!.fuelType
      : 'GASOLINE_PETROL';
  late String _unit = _record?.unit.isNotEmpty == true ? _record!.unit : 'LTR';
  late final _quantity = TextEditingController(text: _text(_record?.quantity));
  late final _rate = TextEditingController(text: _text(_record?.rate));
  late final _slip = TextEditingController(text: _record?.slipNo);
  late final _notes = TextEditingController(text: _record?.notes);

  static String _text(double? value) =>
      value == null ? '' : assetLogDecimal(value);

  @override
  void initState() {
    super.initState();
    _options.suppliers.load();
    if (_record == null) _options.assets.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _supplierSearch.dispose();
    _quantity.dispose();
    _rate.dispose();
    _slip.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    if (record == null && _assetId == null) {
      return assetLogRefuse('Select an asset');
    }
    final date = _date;
    if (date == null) return assetLogRefuse('Select the fuel date');
    final quantity = assetLogNumber(_quantity.text);
    if (quantity == null || quantity <= 0) {
      return assetLogRefuse('Enter a quantity above zero');
    }
    final rate = assetLogNumber(_rate.text);
    if (rate == null || rate <= 0) {
      return assetLogRefuse('Enter a rate per unit above zero');
    }
    final supplier = _supplierId;
    if (supplier == null) return assetLogRefuse('Select the supplier');
    final slip = _slip.text.trim();
    if (slip.isEmpty) return assetLogRefuse('Enter the slip number');
    final notes = _notes.text.trim();

    final data = <String, dynamic>{
      'fuel_date': date,
      'fuel_type': _fuelType,
      'quantity': quantity,
      'unit': _unit,
      'rate_per_unit': rate,
      'supplier': supplier,
      'slip_no': slip,
      'notes': notes,
    };
    if (record == null) return widget.onSave({'asset': _assetId, ...data});

    final before = {
      'fuel_date': record.fuelDate,
      'fuel_type': record.fuelType,
      'quantity': record.quantity,
      'unit': record.unit,
      'rate_per_unit': record.rate,
      'supplier': record.supplierId,
      'slip_no': record.slipNo,
      'notes': record.notes,
    };
    final changes = {
      for (final entry in data.entries)
        if (entry.value != before[entry.key]) entry.key: entry.value,
    };
    if (changes.isEmpty) return assetLogRefuse('Nothing has changed');
    return widget.onSave(changes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      final types = widget.fuelTypes.isEmpty
          ? assetFuelTypeNames
          : widget.fuelTypes;
      final units = widget.fuelUnits.isEmpty
          ? assetFuelUnitNames
          : widget.fuelUnits;
      final quantity = assetLogNumber(_quantity.text);
      final rate = assetLogNumber(_rate.text);
      return AssetFormSheet(
        icon: record == null
            ? Icons.local_gas_station_rounded
            : Icons.edit_rounded,
        title: record == null ? 'New Fuel Log' : 'Edit Fuel Log',
        submitLabel: record == null ? 'Record Fuel' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (record != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text('${record.assetName} (${record.assetCode})'),
              subtitle: const Text('The asset that was fuelled'),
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
          RequisitionDateField(
            label: 'Fuel Date',
            isRequired: true,
            value: _date,
            onChanged: (v) => setState(() => _date = v),
          ),
          AssetChoiceField(
            label: 'Fuel Type',
            hint: 'Select the fuel type',
            isRequired: true,
            choices: types,
            value: _fuelType,
            onChanged: (v) => setState(() => _fuelType = v ?? _fuelType),
          ),
          assetLogNumberField(
            label: 'Quantity',
            controller: _quantity,
            isRequired: true,
            onChanged: () => setState(() {}),
          ),
          AssetChoiceField(
            label: 'Unit',
            hint: 'Select the unit',
            isRequired: true,
            choices: units,
            value: _unit,
            onChanged: (v) => setState(() => _unit = v ?? _unit),
          ),
          assetLogNumberField(
            label: 'Rate Per Unit',
            controller: _rate,
            isRequired: true,
            onChanged: () => setState(() {}),
          ),
          if (quantity != null && rate != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.payments_outlined),
              title: Text(assetQuantity(quantity * rate)),
              subtitle: const Text('Total cost'),
            ),
          AssetPickerField(
            picker: _options.suppliers,
            search: _supplierSearch,
            label: 'Supplier',
            hint: 'Select the supplier',
            isRequired: true,
            selectedId: _supplierId,
            known: record?.supplierId == null
                ? null
                : AssetOption(
                    id: record!.supplierId!,
                    label: record.supplierName ?? record.supplierId!,
                  ),
            onChanged: (id) => setState(() => _supplierId = id),
          ),
          CustomTextFormField(
            label: 'Slip No',
            hint: 'The fuel slip number',
            controller: _slip,
            isRequired: true,
            maxLines: 1,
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
