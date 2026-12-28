import 'package:material_ui/material_ui.dart';

/// The page's note over a group of figures.
class FormNote extends StatelessWidget {
  final String text;

  const FormNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall);
}

/// One row of the form's lines: a title, a caption and the fields it holds.
class FormLineCard extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String caption;

  /// The fields, a list to each row.
  final List<List<Widget>> fields;
  final bool highlighted;

  const FormLineCard({
    super.key,
    this.leading,
    required this.title,
    required this.caption,
    this.fields = const [],
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.5)
              : theme.dividerColor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                ?leading,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(caption, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            for (final row in fields)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [for (final field in row) Expanded(child: field)],
              ),
          ],
        ),
      ),
    );
  }
}
