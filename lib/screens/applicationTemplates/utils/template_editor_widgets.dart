import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';

/// A switch row sized for the editor's panel: the body text size rather than
/// the list-tile default, which is large next to the rest of the controls.
class EditorSwitchTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;

  /// Null disables the switch (a viewer).
  final ValueChanged<bool>? onChanged;

  const EditorSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: theme.textTheme.bodyMedium),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: theme.textTheme.labelLarge),
      value: value,
      onChanged: onChanged,
    );
  }
}

// ── text field with a placeholder menu ──────────────────────────────────────

/// A block's text field, with an "Insert placeholder" button that adds a
/// `{{key}}` at the caret. Used by every block form that has prose.
class TemplateTextField extends StatefulWidget {
  final String label;
  final String? help;
  final String initialValue;
  final int lines;
  final bool readOnly;

  /// Null for a field that cannot carry placeholders.
  final List<TemplatePlaceholder>? placeholders;
  final ValueChanged<String> onChanged;

  const TemplateTextField({
    super.key,
    required this.label,
    required this.initialValue,
    required this.lines,
    required this.readOnly,
    required this.onChanged,
    this.help,
    this.placeholders,
  });

  @override
  State<TemplateTextField> createState() => _TemplateTextFieldState();
}

class _TemplateTextFieldState extends State<TemplateTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickPlaceholder() async {
    final key = await showAppSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          _PlaceholderSheet(placeholders: widget.placeholders ?? const []),
    );
    if (key == null || !mounted) return;
    _insert('{{$key}}');
  }

  /// At the caret, not the end — an author is usually mid-sentence.
  void _insert(String token) {
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = text.replaceRange(start, end, token);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final canInsert =
        !widget.readOnly &&
        widget.placeholders != null &&
        widget.placeholders!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextFormField(
          label: widget.label,
          controller: _controller,
          enabled: !widget.readOnly,
          minLines: widget.lines,
          maxLines: widget.lines < 4 ? 6 : 14,
          textInputType: TextInputType.multiline,
          onChanged: (value) => widget.onChanged(value ?? ''),
        ),
        // Under the field: on the label's row its touch target pushes the
        // label away from the field.
        if (widget.help != null || canInsert)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: widget.help == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Text(
                          widget.help!,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
              ),
              if (canInsert)
                TextButton.icon(
                  onPressed: _pickPlaceholder,
                  icon: const Icon(Icons.data_object_rounded, size: 18),
                  label: const Text('Insert placeholder'),
                ),
            ],
          ),
      ],
    );
  }
}

/// The insert menu: placeholders grouped by where their value comes from.
class _PlaceholderSheet extends StatelessWidget {
  final List<TemplatePlaceholder> placeholders;

  const _PlaceholderSheet({required this.placeholders});

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TemplatePlaceholder>>{};
    for (final entry in placeholders.where((p) => p.available)) {
      groups.putIfAbsent(entry.group, () => []).add(entry);
    }
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.0),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.data_object_rounded,
              title: 'Insert placeholder',
              onClose: () => Navigator.pop(context),
            ),
            for (final group in groups.entries) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
                  child: Text(
                    group.key.toUpperCase(),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: group.value.length,
                itemBuilder: (context, index) {
                  final entry = group.value[index];
                  return ListTile(
                    dense: true,
                    title: Text(entry.label),
                    trailing: Text(
                      entry.key,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                    onTap: () => Navigator.pop(context, entry.key),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── number stepper ──────────────────────────────────────────────────────────

/// `− 12 pt +`, for a bounded whole number.
class TemplateNumberStepper extends StatelessWidget {
  final String label;
  final String unit;
  final int value;
  final int min;
  final int max;
  final int step;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const TemplateNumberStepper({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
        IconButton.outlined(
          tooltip: 'Decrease',
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value > min
              ? () => onChanged((value - step).clamp(min, max))
              : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 72,
          child: Text(
            '$value $unit',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: 'Increase',
          visualDensity: VisualDensity.compact,
          onPressed: enabled && value < max
              ? () => onChanged((value + step).clamp(min, max))
              : null,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}
