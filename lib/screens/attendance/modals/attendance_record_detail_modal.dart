import 'package:material_ui/material_ui.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../utils/color_resolver.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/cards/sections.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../widgets/punch_list.dart';
import '../../../utils/date_formats.dart';

/// One record's punches, shift and remarks: what a list card opens.
class AttendanceRecordDetailModal extends StatefulWidget {
  final AttendanceRecordListItemModel record;
  final String statusLabel;
  final Future<AttendanceRecordDetailModel> Function() load;

  const AttendanceRecordDetailModal({
    super.key,
    required this.record,
    required this.statusLabel,
    required this.load,
  });

  @override
  State<AttendanceRecordDetailModal> createState() =>
      _AttendanceRecordDetailModalState();
}

class _AttendanceRecordDetailModalState
    extends State<AttendanceRecordDetailModal> {
  late Future<AttendanceRecordDetailModel> _detail = widget.load();

  void _retry() {
    setState(() {
      _detail = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.access_time_filled_rounded,
              title: 'Punches & Remarks',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              sliver: SliverToBoxAdapter(child: _identity(context)),
            ),
            FutureBuilder<AttendanceRecordDetailModel>(
              future: _detail,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _error(context, snapshot.error),
                  );
                }
                return SliverList.list(
                  children: _sections(context, snapshot.requireData),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _identity(BuildContext context) {
    final record = widget.record;
    final date = DateTime.tryParse(record.date);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.employeeName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    [
                      'ID: ${record.employee}',
                      date == null
                          ? record.date
                          : dateFormat('EEE, dd MMM yyyy').format(date),
                    ].join(' • '),
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            SolidColorChip(
              label: widget.statusLabel,
              color: ColorResolver.attendanceStatusColor(record.status),
              fontSize: theme.textTheme.labelLarge?.fontSize,
            ),
          ],
        ),
        if (record.isProvisional)
          OutlinedInfoCard(
            isExpanded: true,
            icon: Icons.help_outline_rounded,
            color: Colors.orange,
            message: record.provisionalReason?.isNotEmpty == true
                ? record.provisionalReason
                : 'The source punch data may be incomplete.',
          ),
      ],
    );
  }

  Widget _error(BuildContext context, Object? error) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          color: AppTheme.dangerColor,
          size: 40,
        ),
        Text(
          error is ApiException && error.message != null
              ? error.message!
              : 'Network error. Please check your connection and try again.',
          textAlign: TextAlign.center,
        ),
        OutlinedButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      ],
    );
  }

  List<Widget> _sections(
    BuildContext context,
    AttendanceRecordDetailModel detail,
  ) {
    final theme = Theme.of(context);
    Widget section(String title, IconData icon, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: SectionCard(
          title: title,
          icon: icon,
          hasOutline: true,
          minHeight: 0,
          child: child,
        ),
      ),
    );

    return [
      if (detail.hasPunchData) ...[
        section(
          'Attendance Summary',
          Icons.widgets_rounded,
          _summary(context, detail),
        ),
        section(
          'All Recorded Punch Logs (${detail.punches.length})',
          Icons.history_rounded,
          detail.punches.isEmpty
              ? Text(
                  'No device punches are stored for this day. The times above '
                  'come from the attendance record itself.',
                  style: theme.textTheme.labelLarge,
                )
              : PunchList(punches: detail.punches),
        ),
      ],
      if (detail.notes.isNotEmpty)
        section(
          'Notes & Details',
          Icons.notes_rounded,
          Text(detail.notes, style: theme.textTheme.bodySmall),
        ),
      section(
        'Manual Remarks',
        Icons.chat_outlined,
        Text(
          detail.remarks.isEmpty
              ? 'No manual remarks available'
              : detail.remarks,
          style: theme.textTheme.bodySmall,
        ),
      ),
    ];
  }

  Widget _summary(BuildContext context, AttendanceRecordDetailModel detail) {
    final theme = Theme.of(context);
    final shift = detail.shift;

    Widget end(String label, String? time, Color color, IconData icon) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                spacing: 4,
                children: [
                  Icon(icon, size: 14, color: color),
                  Flexible(
                    child: Text(label, style: theme.textTheme.labelLarge),
                  ),
                ],
              ),
              Text(
                time ?? '—',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        GenericChip(
          label: 'Total Punches: ${detail.totalPunches}',
          color: AppTheme.primaryColor,
        ),
        Row(
          spacing: 12,
          children: [
            end(
              'First check-in',
              detail.firstCheckIn,
              Colors.green,
              Icons.login_rounded,
            ),
            end(
              'Last check-out',
              detail.lastCheckOut,
              AppTheme.dangerColor,
              Icons.logout_rounded,
            ),
          ],
        ),
        if (shift != null) ...[
          const Divider(height: 1),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Shift Schedule',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (shift.is24HourShift)
                const GenericChip(label: '24-hour shift', color: Colors.blue)
              else if (shift.isNightShift)
                const GenericChip(label: 'Night shift', color: Colors.blue),
              if (shift.isAssumed)
                const Tooltip(
                  message:
                      'No work schedule found for this employee, so a default '
                      'shift was assumed',
                  triggerMode: TooltipTriggerMode.tap,
                  child: GenericChip(label: 'Assumed', color: Colors.orange),
                ),
            ],
          ),
          Text(
            'Start: ${shift.startTime ?? '—'}  •  End: ${shift.endTime ?? '—'}',
            style: theme.textTheme.labelLarge,
          ),
          if (shift.punchWindowStart != null && shift.punchWindowEnd != null)
            Text(
              'Punches counted: ${shift.punchWindowStart} – '
              '${shift.punchWindowEnd}',
              style: theme.textTheme.labelLarge,
            ),
        ],
      ],
    );
  }
}
