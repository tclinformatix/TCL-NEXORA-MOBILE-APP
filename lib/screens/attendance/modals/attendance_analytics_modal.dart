import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/attendance/attendance_records_models.dart';
import '../../../providers/attendanceProviders/attendance_record_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/color_resolver.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../widgets/analytics_kpi_tile.dart';
import '../utils/attendance_records_utils.dart';

// ── Attendance Analytics Modal ────────────────────────────────────────────────

class AttendanceAnalyticsModal extends StatelessWidget {
  const AttendanceAnalyticsModal({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AttendanceRecordProvider>(
      builder: (context, provider, _) {
        final summary = provider.summary;
        final counts = statusCounts(summary);

        void selectAndClose(String? status) {
          provider.selectStatus(status);
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.bar_chart_rounded,
                  title: 'Attendance Analytics Summary',
                  onClose: () => Navigator.pop(context),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      _StatusDonutCard(summary: summary, counts: counts),
                      const SizedBox(height: 20),
                      Text(
                        'Tap a tile to filter the records by that status.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = constraints.maxWidth > 700
                              ? 4
                              : constraints.maxWidth > 420
                              ? 3
                              : 2;
                          return GridView.count(
                            crossAxisCount: crossAxisCount,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 1.6,
                            children: [
                              AnalyticsKpiTile(
                                icon: Icons.groups_2_rounded,
                                label: 'Total Records',
                                value: summary.totalRecords.toString(),
                                color: AppTheme.primaryColor,
                                showLeftBorder: true,
                                isSelected: provider.selectedStatus == null,
                                onTap: () => selectAndClose(null),
                              ),
                              for (final status in attendanceStatusOrder)
                                AnalyticsKpiTile(
                                  icon: statusIcon(status),
                                  label:
                                      provider.statusChoices[status] ?? status,
                                  value: (counts[status] ?? 0).toString(),
                                  color: ColorResolver.attendanceStatusColor(
                                    status,
                                  ),
                                  showLeftBorder: true,
                                  isSelected: provider.selectedStatus == status,
                                  onTap: () => selectAndClose(status),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusDonutCard extends StatelessWidget {
  final AttendanceRecordsSummaryModel summary;
  final Map<String, int> counts;

  const _StatusDonutCard({required this.summary, required this.counts});

  @override
  Widget build(BuildContext context) {
    final total = summary.totalRecords;
    final presentRate = total > 0 ? (summary.presentCount / total * 100) : 0.0;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pie_chart_rounded,
                  color: AppTheme.primaryColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Status Distribution',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 160,
                height: 160,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 160,
                      height: 160,
                      child: CircularProgressIndicator(
                        backgroundColor: Colors.blueGrey.withAlpha(60),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.green.shade400
                            : Colors.green.shade600,
                        strokeAlign: BorderSide.strokeAlignInside,
                        strokeWidth: 20,
                        strokeCap: StrokeCap.round,
                        value: presentRate / 100,
                      ),
                    ),

                    SizedBox(
                      width: 120,
                      height: 120,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${presentRate.toStringAsFixed(0)}%',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Present Rate',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (total > 0) ...[
              const SizedBox(height: 12),
              const Divider(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final status in attendanceStatusOrder)
                    if ((counts[status] ?? 0) > 0)
                      _LegendDot(
                        color: ColorResolver.attendanceStatusColor(status),
                        label:
                            '${status.replaceAll('_', ' ')} ${counts[status]} (${(((counts[status] ?? 0) / total) * 100).toStringAsFixed(0)}%)',
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}
