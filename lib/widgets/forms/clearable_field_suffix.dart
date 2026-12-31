import 'package:material_ui/material_ui.dart';

/// The suffix of a field that can be emptied: the field's own [icon], with a
/// clear button before it while [onClear] is set.
///
/// The button lives inside the field, which is tall enough for its touch
/// target. On the label's row the same target made the row twice as tall as the
/// label and pushed the field away from it.
class ClearableFieldSuffix extends StatelessWidget {
  final VoidCallback? onClear;

  /// The dropdown's arrow, a date field's calendar.
  final Widget icon;

  const ClearableFieldSuffix({super.key, required this.icon, this.onClear});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (onClear != null)
        IconButton(
          tooltip: 'Clear',
          onPressed: onClear,
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      // The square a lone suffix icon gets, so it stays put. As tall as the
      // button whether or not that is there, so a compact field does not grow
      // once it has a value.
      SizedBox.square(
        dimension: kMinInteractiveDimension,
        child: Center(child: icon),
      ),
    ],
  );
}
