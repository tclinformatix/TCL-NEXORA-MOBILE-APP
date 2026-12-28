import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/erp/erp_widgets.dart';

/// Says what is wrong with the form, and keeps it open.
bool assetLogRefuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// The number [text] holds; null when empty or not one.
double? assetLogNumber(String text) => double.tryParse(text.trim());

/// What a number goes to the server as: whole when it is, else as typed.
String assetLogDecimal(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

/// A decimal number field.
CustomTextFormField assetLogNumberField({
  required String label,
  required TextEditingController controller,
  String? hint,
  bool isRequired = false,
  bool whole = false,
  VoidCallback? onChanged,
}) => CustomTextFormField(
  label: label,
  hint: hint,
  controller: controller,
  isRequired: isRequired,
  textInputType: TextInputType.numberWithOptions(decimal: !whole),
  inputFormatters: [
    FilteringTextInputFormatter.allow(RegExp(whole ? r'\d*' : r'\d*\.?\d*')),
  ],
  onChanged: onChanged == null ? null : (_) => onChanged(),
);

/// Opens [form] in a sheet and, when it sends its data, creates the record.
/// Returns the new record's id, or null when nothing was made.
Future<String?> showAssetLogCreate(
  BuildContext context, {
  required String noun,
  required Future<String> Function(Map<String, dynamic> data) create,
  required Widget Function(Future<bool> Function(Map<String, dynamic>) onSave)
  form,
}) async {
  String? created;
  await showErpSheet<void>(
    context,
    form((data) async {
      final id = await createAssetLog(() => create(data), noun: noun);
      created = id;
      return id != null;
    }),
  );
  return created;
}

/// `13:05:00` as a time; null when it is not one.
TimeOfDay? assetLogParseTime(String? value) {
  final parts = (value ?? '').split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

/// A time as the server takes it: `13:05:00`.
String assetLogFormatTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}:00';

/// The hours between two times, passing midnight when [end] is not after
/// [start], as the server counts them.
double assetLogHoursBetween(TimeOfDay start, TimeOfDay end) {
  var minutes = (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute);
  if (minutes <= 0) minutes += 24 * 60;
  return minutes / 60;
}

/// A field that opens the clock.
class AssetTimeField extends StatefulWidget {
  final String label;
  final TimeOfDay? value;
  final bool isRequired;
  final ValueChanged<TimeOfDay> onChanged;

  const AssetTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
  });

  @override
  State<AssetTimeField> createState() => _AssetTimeFieldState();
}

class _AssetTimeFieldState extends State<AssetTimeField> {
  late final _controller = TextEditingController();

  String _text(BuildContext context) => widget.value?.format(context) ?? '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: widget.value ?? TimeOfDay.now(),
    );
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    _controller.text = _text(context);
    return CustomTextFormField(
      label: widget.label,
      hint: 'Select the time',
      controller: _controller,
      isRequired: widget.isRequired,
      isReadOnly: true,
      onTap: _pick,
      suffixIcon: const Icon(Icons.access_time_rounded),
    );
  }
}
