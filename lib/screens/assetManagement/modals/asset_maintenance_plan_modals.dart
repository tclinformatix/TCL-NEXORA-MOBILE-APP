import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_maintenance_plan_models.dart';
import '../../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../../repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import '../../../utils/api_endpoints.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import '../utils/asset_log_form.dart';
import '../utils/asset_setup_widgets.dart';

/// Shows the new plan form and creates what it sends. Returns the new plan's
/// id, or null when nothing was made.
Future<String?> showAssetMaintenancePlanCreate(
  BuildContext context, {
  required String companyId,
}) {
  final repository = context.read<AssetMaintenancePlanRepository>();
  return showAssetLogCreate(
    context,
    noun: 'maintenance plan',
    create: repository.createMaintenancePlan,
    form: (onSave) => AssetMaintenancePlanFormModal(
      repository: repository,
      companyId: companyId,
      onSave: onSave,
    ),
  );
}

/// A plan comes due after a number of days or of running hours, never both.
enum _Interval { days, hours }

/// Plans an asset's servicing, or edits [record], whose asset stays.
class AssetMaintenancePlanFormModal extends StatefulWidget {
  final AssetMaintenancePlanRepository repository;
  final String companyId;
  final MaintenancePlanRecord? record;

  /// Gets a whole new plan, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetMaintenancePlanFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetMaintenancePlanFormModal> createState() =>
      _AssetMaintenancePlanFormModalState();
}

class _AssetMaintenancePlanFormModalState
    extends State<AssetMaintenancePlanFormModal> {
  late final AssetLogOptions _options = AssetLogOptions(
    widget.repository,
    ApiEndpoints.assetMaintenancePlanUtils,
    companyId: widget.companyId,
  );
  late final _assetSearch = DebouncedSearchController(
    (q) => _options.assets.search(q),
  );

  MaintenancePlanRecord? get _record => widget.record;

  String? _assetId;
  late _Interval _interval = _record?.isByDays == false
      ? _Interval.hours
      : _Interval.days;
  late String? _lastDate = _record?.lastServiceDate;
  late bool _active = _record?.active ?? true;

  late final _name = TextEditingController(text: _record?.name);
  late final _every = TextEditingController(
    text: _record == null
        ? ''
        : _record!.isByDays
        ? '${_record!.intervalDays}'
        : assetLogDecimal(_record!.intervalHours ?? 0),
  );
  late final _lastHours = TextEditingController(
    text: _record?.lastServiceHours == null
        ? ''
        : assetLogDecimal(_record!.lastServiceHours!),
  );

  @override
  void initState() {
    super.initState();
    if (_record == null) _options.assets.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _assetSearch.dispose();
    _name.dispose();
    _every.dispose();
    _lastHours.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final record = _record;
    if (record == null && _assetId == null) {
      return assetLogRefuse('Select an asset');
    }
    final name = _name.text.trim();
    if (name.isEmpty || name.length > 150) {
      return assetLogRefuse('Enter a plan name of up to 150 characters');
    }
    final every = assetLogNumber(_every.text);
    if (every == null || every <= 0) {
      return assetLogRefuse(
        'Enter the interval in ${_interval == _Interval.days ? 'days' : 'hours'}, above zero',
      );
    }
    final lastHours = _lastHours.text.trim().isEmpty
        ? null
        : assetLogNumber(_lastHours.text);
    if (_lastHours.text.trim().isNotEmpty && lastHours == null) {
      return assetLogRefuse('Enter the hour meter as a number');
    }
    final lastDate = _lastDate;
    if (lastDate != null &&
        (DateTime.tryParse(lastDate)?.isAfter(DateTime.now()) ?? false)) {
      return assetLogRefuse('The last service cannot be in the future');
    }

    final data = <String, dynamic>{
      'name': name,
      'interval_days': _interval == _Interval.days ? every.round() : null,
      'interval_hours': _interval == _Interval.hours ? every : null,
      'last_service_date': lastDate,
      'last_service_hour_meter': lastHours,
      'active': _active,
    };
    if (record == null) return widget.onSave({'asset': _assetId, ...data});

    final before = {
      'name': record.name,
      'interval_days': record.intervalDays,
      'interval_hours': record.intervalHours,
      'last_service_date': record.lastServiceDate,
      'last_service_hour_meter': record.lastServiceHours,
      'active': record.active,
    };
    final changes = {
      for (final entry in data.entries)
        if (entry.value != before[entry.key]) entry.key: entry.value,
    };
    if (changes.isEmpty) return assetLogRefuse('Nothing has changed');
    // The server wants one interval and not the other, so both are sent when
    // either changed.
    if (changes.containsKey('interval_days') ||
        changes.containsKey('interval_hours')) {
      changes['interval_days'] = data['interval_days'];
      changes['interval_hours'] = data['interval_hours'];
    }
    return widget.onSave(changes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      return AssetFormSheet(
        icon: record == null ? Icons.build_circle_outlined : Icons.edit_rounded,
        title: record == null
            ? 'New Maintenance Plan'
            : 'Edit Maintenance Plan',
        submitLabel: record == null ? 'Create Plan' : 'Save Changes',
        onSubmit: _submit,
        children: [
          if (record != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text('${record.assetName} (${record.assetCode})'),
              subtitle: const Text('The asset being serviced'),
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
          CustomTextFormField(
            label: 'Plan Name',
            hint: 'Such as "Engine oil change"',
            controller: _name,
            isRequired: true,
            maxLines: 1,
          ),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<_Interval>(
              groupValue: _interval,
              onValueChanged: (v) {
                if (v != null) setState(() => _interval = v);
              },
              children: const {
                _Interval.days: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Every N days'),
                ),
                _Interval.hours: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Every N hours'),
                ),
              },
            ),
          ),
          assetLogNumberField(
            label: _interval == _Interval.days
                ? 'Interval (Days)'
                : 'Interval (Hours)',
            controller: _every,
            isRequired: true,
            whole: _interval == _Interval.days,
          ),
          RequisitionDateField(
            label: 'Last Service Date',
            value: _lastDate,
            onChanged: (v) => setState(() => _lastDate = v),
          ),
          assetLogNumberField(
            label: 'Last Service Hour Meter (hrs)',
            controller: _lastHours,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active Plan'),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
        ],
      );
    },
  );
}
