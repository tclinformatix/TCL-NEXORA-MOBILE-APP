import 'package:material_ui/material_ui.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../dashboards/utils/workspace_deep_links.dart';

/// "Applied for Leave" / "Applied for Regularization" on a day with a request
/// still awaiting a decision. Each opens that request; the server names it by
/// its web link, from which the id is read.
class PendingRequestChips extends StatelessWidget {
  final AttendanceRecordLeaveDetailsModel? leave;
  final AttendanceRecordRegularizationDetailsModel? regularization;

  const PendingRequestChips({super.key, this.leave, this.regularization});

  /// Whether there is anything to show, so callers can leave out the spacing.
  static bool hasAny(
    AttendanceRecordLeaveDetailsModel? leave,
    AttendanceRecordRegularizationDetailsModel? regularization,
  ) =>
      (leave?.appliedForLeave ?? false) ||
      (regularization?.appliedForRegularization ?? false);

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (leave?.appliedForLeave ?? false)
          _RequestChip(
            label: 'Applied for Leave',
            color: Colors.teal,
            link: leave?.link,
          ),
        if (regularization?.appliedForRegularization ?? false)
          _RequestChip(
            label: 'Applied for Regularization',
            color: Colors.amber.shade800,
            link: regularization?.link,
          ),
      ],
    );
  }
}

class _RequestChip extends StatelessWidget {
  final String label;
  final Color color;
  final String? link;

  const _RequestChip({
    required this.label,
    required this.color,
    required this.link,
  });

  @override
  Widget build(BuildContext context) {
    // Without a usable link the chip still says so, but leads nowhere.
    final target = workspaceLink(link);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(8),
    );

    return Material(
      color: color.withAlpha(40),
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: target == null
            ? null
            : () => Navigator.of(
                context,
              ).pushNamed(target.route, arguments: target.arguments),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (target != null)
                Icon(Icons.chevron_right_rounded, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
