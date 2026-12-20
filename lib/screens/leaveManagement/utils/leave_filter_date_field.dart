import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../utils/date_formats.dart';

/// Read-only date field used by the leave list filters (Start Date / End
/// Date): opens a date picker on tap and shows a clear button once a date is
/// chosen. The caller owns [controller] (it shows the picked date as
/// `yyyy-MM-dd`) and the picked value via [onChanged] (null when cleared).
class LeaveFilterDateField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final DateTime? selectedDate;
  final ValueChanged<DateTime?> onChanged;

  const LeaveFilterDateField({
    super.key,
    required this.controller,
    required this.label,
    required this.selectedDate,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      isDense: true,
      controller: controller,
      label: label,
      hint: 'Select date',
      isReadOnly: true,
      suffixIcon: selectedDate == null
          ? const Icon(Icons.calendar_today_outlined, size: 18)
          : IconButton(
              tooltip: 'Clear $label',
              onPressed: () {
                controller.clear();
                onChanged(null);
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
      onTap: () async {
        final picked = await showAppDatePicker(
          context: context,
          initialDate: selectedDate ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked == null) return;
        controller.text = dateFormat('yyyy-MM-dd').format(picked);
        onChanged(picked);
      },
    );
  }
}
