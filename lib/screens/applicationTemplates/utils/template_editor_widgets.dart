import 'package:material_ui/material_ui.dart';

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
    return SwitchListTile(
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
