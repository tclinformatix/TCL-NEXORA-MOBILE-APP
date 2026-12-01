import 'package:material_ui/material_ui.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../widgets/general/chips.dart';

/// A day's device punches in order. The first reads as the way in and the last
/// as the way out.
class PunchList extends StatelessWidget {
  final List<AttendancePunchModel> punches;

  const PunchList({super.key, required this.punches});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (index, punch) in punches.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '#${index + 1}',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        punch.time,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_detail(punch).isNotEmpty)
                        Text(
                          _detail(punch),
                          style: theme.textTheme.labelLarge,
                        ),
                    ],
                  ),
                ),
                if (index == 0)
                  const GenericChip(label: 'IN', color: Colors.green)
                else if (index == punches.length - 1)
                  const GenericChip(label: 'OUT', color: Colors.red),
              ],
            ),
          ),
      ],
    );
  }

  static String _detail(AttendancePunchModel punch) => [
    punch.dateTime,
    punch.state,
    punch.location,
    punch.terminal,
  ].whereType<String>().where((part) => part.isNotEmpty).join(' • ');
}
