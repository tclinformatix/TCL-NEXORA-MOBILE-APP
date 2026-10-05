import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/my_leave_request_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/chips.dart';

// Building blocks of the My Leave Requests → Leave Balance dashboard: KPI
// tiles, per-policy quota cards and the comprehensive matrix. Feature-owned
// (the look is deliberately close to other dashboards, but not shared with
// them).

const _takenColor = Color(0xFFF5B301);
const _pendingColor = Color(0xFF12B7D4);
const _usableColor = Color(0xFF22C55E);
const _balanceColor = Color(0xFF4A9BFF);

/// "4", "2.5" — whole numbers without a decimal point.
String formatLeaveDays(double value) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// "1 Day" / "4 Days".
String formatLeaveDaysLabel(double value) =>
    '${formatLeaveDays(value)} ${value == 1 ? 'Day' : 'Days'}';

IconData _policyIcon(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('casual')) return Icons.wb_sunny_outlined;
  if (lower.contains('medical') || lower.contains('sick')) {
    return Icons.medical_services_outlined;
  }
  if (lower.contains('earn') || lower.contains('annual')) {
    return Icons.beach_access_outlined;
  }
  if (lower.contains('maternity') || lower.contains('paternity')) {
    return Icons.child_care_rounded;
  }
  return Icons.event_note_outlined;
}

const _policyPalette = [
  Color(0xFFF5B301),
  Color(0xFFE96767),
  Color(0xFF12B7D4),
  Color(0xFF9035E3),
  Color(0xFF22C55E),
];

Color _policyColor(int index) => _policyPalette[index % _policyPalette.length];

ShapeDecoration _surface(BuildContext context, {double radius = 12}) {
  final theme = Theme.of(context);
  return ShapeDecoration(
    color: theme.cardTheme.color,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: theme.dividerColor.withAlpha(90)),
    ),
  );
}

/// taken / pending / usable split of a quota as one stacked bar.
class LeaveQuotaBar extends StatelessWidget {
  final MyLeaveBalanceModel balance;
  final double height;
  final double barHeight;

  const LeaveQuotaBar({
    super.key,
    required this.balance,
    this.height = 26,
    this.barHeight = 12,
  });

  @override
  Widget build(BuildContext context) {
    return AppStackedBarChart(
      fallbackColor: AppTheme.primaryColor,
      height: height,
      barHeight: barHeight,
      borderRadius: barHeight / 2,
      emptyLabel: 'No quota',
      valueFormatter: (value) => formatLeaveDays(value.toDouble()),
      data: [
        ChartDataPoint(
          name: 'Taken',
          value: balance.totalUsedDays,
          color: _takenColor,
        ),
        ChartDataPoint(
          name: 'Pending',
          value: balance.pendingLeaveDays,
          color: _pendingColor,
        ),
        ChartDataPoint(
          name: 'Usable',
          value: balance.usableLeaveDays,
          color: _usableColor,
        ),
      ],
    );
  }
}

/// One headline figure ("Usable Now — 4 Days") with a caption underneath.
class LeaveBalanceKpiTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final Color color;
  final IconData icon;

  const LeaveBalanceKpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _surface(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withAlpha(36),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
            ],
          ),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(caption, style: textTheme.labelMedium),
        ],
      ),
    );
  }
}

/// Quota card for one leave policy: usable-now headline, bookable badge, the
/// taken / pending / usable bar and the four core figures.
class LeavePolicyBalanceCard extends StatelessWidget {
  final MyLeaveBalanceModel balance;
  final int index;

  const LeavePolicyBalanceCard({
    super.key,
    required this.balance,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = _policyColor(index);
    final bookablePercent = (balance.bookableFraction * 100).round();
    final bookableColor = bookablePercent == 0
        ? AppTheme.dangerColor
        : _usableColor;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _surface(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              _IconBadge(icon: _policyIcon(balance.policyName), color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balance.policyName,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Calendar Year ${balance.year}',
                      style: textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedChip(
                label:
                    'Quota: ${formatLeaveDaysLabel(balance.annualLeaveEntitlement)}',
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const Divider(height: 1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('USABLE NOW', style: textTheme.labelMedium),
                    Text.rich(
                      TextSpan(
                        text: formatLeaveDays(balance.usableLeaveDays),
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        children: [
                          TextSpan(
                            text:
                                ' / ${formatLeaveDaysLabel(balance.annualLeaveEntitlement)}',
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedChip(
                label: '$bookablePercent% Bookable',
                color: bookableColor,
              ),
            ],
          ),
          Column(
            spacing: 2,
            children: [
              LeaveQuotaBar(balance: balance),
              Row(
                children: [
                  _barLabel(
                    context,
                    '${formatLeaveDays(balance.totalUsedDays)} taken',
                    _takenColor,
                    Alignment.centerLeft,
                  ),
                  _barLabel(
                    context,
                    '${formatLeaveDays(balance.pendingLeaveDays)} pending',
                    _pendingColor,
                    Alignment.center,
                  ),
                  _barLabel(
                    context,
                    '${formatLeaveDays(balance.usableLeaveDays)} usable',
                    _usableColor,
                    Alignment.centerRight,
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: 1),
          Row(
            spacing: 8,
            children: [
              _StatTile(
                label: 'Entitlement',
                value: formatLeaveDaysLabel(balance.annualLeaveEntitlement),
              ),
              _StatTile(
                label: 'Carry Fwd',
                value: formatLeaveDaysLabel(balance.carryForwardBalance),
                color: _pendingColor,
              ),
              _StatTile(
                label: 'Taken',
                value: formatLeaveDaysLabel(balance.totalUsedDays),
                color: _takenColor,
              ),
              _StatTile(
                label: 'Balance',
                value: formatLeaveDaysLabel(balance.leaveBalance),
                color: _balanceColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Equal-width slots that scale their text down instead of overflowing on
  /// narrow (phone-width) cards.
  Widget _barLabel(
    BuildContext context,
    String text,
    Color color,
    Alignment alignment,
  ) => Expanded(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    ),
  );
}

/// The "Comprehensive Leave Balance Matrix": every policy as one table row.
/// Horizontally scrollable so the columns keep a readable width on phones.
class LeaveBalanceMatrix extends StatelessWidget {
  final List<MyLeaveBalanceModel> balances;
  final int year;

  const LeaveBalanceMatrix({
    super.key,
    required this.balances,
    required this.year,
  });

  static const _columnWidths = <int, TableColumnWidth>{
    0: FixedColumnWidth(36),
    1: FixedColumnWidth(180),
    2: FixedColumnWidth(64),
    3: FixedColumnWidth(96),
    4: FixedColumnWidth(96),
    5: FixedColumnWidth(96),
    6: FixedColumnWidth(88),
    7: FixedColumnWidth(88),
    8: FixedColumnWidth(96),
    9: FixedColumnWidth(160),
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final headerStyle = textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.bold,
    );

    Widget cell(Widget child, {Alignment alignment = Alignment.center}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Align(alignment: alignment, child: child),
        );

    Widget header(String label, {Alignment alignment = Alignment.center}) =>
        cell(Text(label, style: headerStyle), alignment: alignment);

    Widget days(double value, Color? color) => cell(
      Text(
        formatLeaveDaysLabel(value),
        style: textTheme.labelLarge?.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    return Container(
      decoration: _surface(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.table_rows_outlined, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comprehensive Leave Balance Matrix',
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('Year $year', style: textTheme.labelMedium),
                    ],
                  ),
                ),

              ],
            ),
          ),
          const Divider(height: 1),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              columnWidths: _columnWidths,
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    header('#'),
                    header('Leave Policy', alignment: Alignment.centerLeft),
                    header('Year'),
                    header('Entitlement'),
                    header('Carried Over'),
                    header('Days Taken'),
                    header('Pending'),
                    header('Balance'),
                    header('Usable Now'),
                    header('Utilization Meter'),
                  ],
                ),
                for (var i = 0; i < balances.length; i++)
                  _row(context, i, balances[i], cell, days),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TableRow _row(
    BuildContext context,
    int index,
    MyLeaveBalanceModel balance,
    Widget Function(Widget, {Alignment alignment}) cell,
    Widget Function(double, Color?) days,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final percent = (balance.utilizedFraction * 100).round();
    return TableRow(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor.withAlpha(90)),
        ),
      ),
      children: [
        cell(Text('${index + 1}', style: textTheme.labelLarge)),
        cell(
          Row(
            children: [
              _IconBadge(
                icon: _policyIcon(balance.policyName),
                color: _policyColor(index),
                size: 30,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  balance.policyName,
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          alignment: Alignment.centerLeft,
        ),
        cell(Text('${balance.year}', style: textTheme.labelLarge)),
        days(balance.annualLeaveEntitlement, null),
        days(balance.carryForwardBalance, _pendingColor),
        days(balance.totalUsedDays, _takenColor),
        days(balance.pendingLeaveDays, _pendingColor),
        days(balance.leaveBalance, _balanceColor),
        days(balance.usableLeaveDays, _usableColor),
        cell(
          Row(
            children: [
              Expanded(
                child: LeaveQuotaBar(
                  balance: balance,
                  height: 14,
                  barHeight: 8,
                ),
              ),
              const SizedBox(width: 8),
              Text('$percent%', style: textTheme.labelMedium),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const _IconBadge({required this.icon, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withAlpha(36),
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Icon(icon, size: size * 0.5, color: color),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _StatTile({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: ShapeDecoration(
          color: Colors.blueGrey.withAlpha(40),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Column(
          spacing: 2,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: textTheme.labelMedium),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
