import 'package:material_ui/material_ui.dart';

class ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;
  final bool? isDense;

  const ReadOnlyField({super.key, required this.label, required this.value, this.isDense});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: InputDecoration(
            isDense: isDense ?? false,
            enabled: false,
          ),
          child: Text(value, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
