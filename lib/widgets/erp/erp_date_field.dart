import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../forms/custom_text_form_field.dart';
import 'erp_widgets.dart';

/// A read-only field that opens the date picker, with a clear button.
class ErpDateField extends StatefulWidget {
  final String label;

  /// `yyyy-MM-dd`, or null when unset.
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool isDense;
  final bool isRequired;
  final DateTime? firstDate;

  const ErpDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isDense = false,
    this.isRequired = false,
    this.firstDate,
  });

  @override
  State<ErpDateField> createState() => _ErpDateFieldState();
}

class _ErpDateFieldState extends State<ErpDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: _display(widget.value),
  );

  static String _display(String? value) {
    return DateTime.tryParse(value ?? '') == null ? '' : erpDate(value);
  }

  @override
  void didUpdateWidget(ErpDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _display(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final first = widget.firstDate ?? DateTime(2000);
    var initial = DateTime.tryParse(widget.value ?? '') ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked != null) widget.onChanged(erpApiDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: widget.label,
      hint: 'Select date',
      isReadOnly: true,
      isDense: widget.isDense,
      isRequired: widget.isRequired,
      maxLines: 1,
      prefixIcon: const Icon(Icons.event_rounded),
      suffixIcon: widget.value == null
          ? null
          : IconButton(
              tooltip: 'Clear ${widget.label}',
              onPressed: () => widget.onChanged(null),
              icon: const Icon(Icons.close_rounded),
            ),
      onTap: _pick,
    );
  }
}
