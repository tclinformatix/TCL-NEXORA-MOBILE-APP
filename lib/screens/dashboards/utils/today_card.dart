import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/dashboards/workspace_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import 'workspace_format.dart';
import 'workspace_widgets.dart';
import '../../../utils/date_formats.dart';
import '../../../theme/app_status_colors.dart';

/// "Where am I in today's shift": the date and time, the shift as a track with
/// now and the arrival on it, and the day's punches.
class TodayCard extends StatefulWidget {
  final WorkspaceDay? today;
  final WorkspaceShift? shift;

  /// A holiday or weekly off, which the summary's day does not say itself.
  final bool isOff;
  final DateTime Function() clock;

  const TodayCard({
    super.key,
    required this.today,
    required this.shift,
    required this.isOff,
    required this.clock,
  });

  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = widget.clock();
    final today = widget.today;
    final status = today?.status;
    final style = status != null
        ? attendanceStyle(status)
        : widget.isOff
        ? attendanceStyle('off')
        : null;

    return WorkspaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateFormat('EEEE, d MMMM').format(now),
                      style: theme.textTheme.labelLarge,
                    ),
                    Text(
                      dateFormat('hh:mm a').format(now),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              GenericChip(
                label: style?.label ?? 'Not recorded yet',
                color:
                    style?.color ??
                    context.statusColors.text(StatusTone.neutral),
              ),
            ],
          ),
          _ShiftTrack(
            shift: widget.shift,
            checkIn: today?.checkIn,
            isOff: widget.isOff,
            now: now,
          ),
          Row(
            children: [
              _Punch(label: 'In', value: today?.checkIn ?? '—'),
              _Punch(label: 'Out', value: today?.checkOut ?? '—'),
              _Punch(
                label: 'Worked',
                value: formatHours(today?.workHours),
                color: AppTheme.primaryColor,
              ),
            ],
          ),
          if ((today?.lateMinutes ?? 0) > 0)
            NoticeBanner(
              icon: Icons.watch_later_outlined,
              color: context.statusColors.readable(
                AppStatusColors.hue(AccentHue.amber),
              ),
              message: '${today!.lateMinutes} minutes late today',
            ),
          if (today?.isRegularized ?? false)
            NoticeBanner(
              icon: Icons.verified_outlined,
              color: context.statusColors.readable(
                AppStatusColors.hue(AccentHue.cyan),
              ),
              message: 'Today was regularized',
            ),
        ],
      ),
    );
  }
}

class _Punch extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _Punch({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Text(label, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}

/// The filled part is time gone, the ring is now, the green dot is when the
/// employee arrived, so a late start shows as the gap between the two.
class _ShiftTrack extends StatelessWidget {
  final WorkspaceShift? shift;
  final String? checkIn;
  final bool isOff;
  final DateTime now;

  const _ShiftTrack({
    required this.shift,
    required this.checkIn,
    required this.isOff,
    required this.now,
  });

  static String _gap(int minutes) =>
      formatHours((minutes < 0 ? 0 : minutes) / 60);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = minutesOfClock(shift?.startTime);
    final rawEnd = minutesOfClock(shift?.endTime);

    String phase;
    Color color;
    double progress = 0;
    double? arrival;
    var showNow = false;

    if (isOff) {
      phase = 'Day off';
      color = context.statusColors.readable(
        AppStatusColors.hue(AccentHue.deepPurple),
      );
    } else if (start == null || rawEnd == null) {
      phase = 'No shift on your schedule';
      color = context.statusColors.text(StatusTone.neutral);
    } else {
      // A shift that ends before it starts runs past midnight.
      final end = rawEnd <= start ? rawEnd + 1440 : rawEnd;
      var current = now.hour * 60 + now.minute;
      if (end > 1440 && current < start) current += 1440;
      showNow = true;
      if (current < start) {
        phase = 'Starts in ${_gap(start - current)}';
        color = context.statusColors.readable(
          AppStatusColors.hue(AccentHue.lightBlue),
        );
      } else if (current >= end) {
        phase = 'Shift finished';
        color = context.statusColors.text(StatusTone.success);
        progress = 1;
      } else {
        phase = '${_gap(end - current)} to go';
        color = AppTheme.primaryColor;
        progress = (current - start) / (end - start);
      }
      var arrived = minutesOfClock(checkIn);
      if (arrived != null) {
        if (end > 1440 && arrived < start) arrived += 1440;
        if (arrived >= start && arrived <= end) {
          arrival = (arrived - start) / (end - start);
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                shift?.name ?? 'Your shift today',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge,
              ),
            ),
            Text(
              phase,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SizedBox(
          height: 16,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeInOutCubic,
            builder: (context, value, _) => LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                Widget dot(double at, double size, Widget child) => Positioned(
                  left: (width - size) * at,
                  top: (16 - size) / 2,
                  width: size,
                  height: size,
                  child: child,
                );
                return Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 4,
                      height: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color.withAlpha(40),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 4,
                      height: 8,
                      width: width * value,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    if (arrival != null)
                      dot(
                        arrival,
                        10,
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.statusColors.text(
                              StatusTone.success,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                    if (showNow)
                      dot(
                        value,
                        16,
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.cardTheme.color,
                            shape: BoxShape.circle,
                            border: Border.all(color: color, width: 3),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        if (shift != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                shift!.startTime ?? '--:--',
                style: theme.textTheme.labelMedium,
              ),
              Text(
                shift!.endTime ?? '--:--',
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
      ],
    );
  }
}
