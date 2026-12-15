import 'package:material_ui/material_ui.dart';
import '../../../utils/date_formats.dart';

class CheckColumn extends StatelessWidget {
  final String label;
  final DateTime? time;
  final String? location;
  final String? method;

  const CheckColumn({
    super.key,
    required this.label,
    this.time,
    this.location,
    this.method,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        Text(
          time != null
              ? dateFormat('MMM dd, hh:mm a').format(time!.toLocal())
              : '-',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (location != null && location!.isNotEmpty) ...[
              _iconEntry(
                context,
                icon: Icons.location_on,
                label: location!,
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ],
            if (method != null && method!.isNotEmpty) ...[
              _iconEntry(
                context,
                icon: Icons.lock,
                label: method!,
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _iconEntry(
      BuildContext context, {
        required IconData icon,
        required String label,
        TextStyle? textStyle,
      }) {
    final resolvedTextStyle =
        textStyle ?? Theme.of(context).textTheme.labelLarge;
    return RichText(
      text: TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(icon, size: resolvedTextStyle!.fontSize! - 1),
            ),
          ),
          TextSpan(text: label, style: resolvedTextStyle),
        ],
      ),
    );
  }
}