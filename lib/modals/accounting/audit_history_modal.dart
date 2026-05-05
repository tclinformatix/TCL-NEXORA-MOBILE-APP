import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/action_log_widgets.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:toastification/toastification.dart';

import '../../models/audit_history_models.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/timeline_entry.dart';

class AuditHistoryModal extends StatefulWidget {
  final VoidCallback fetchHistory;
  final AuditHistoryResponse? modelHistory;
  final DataUiStatus status;
  final String? error;

  const AuditHistoryModal({
    super.key,
    required this.fetchHistory,
    required this.modelHistory,
    required this.status,
    required this.error,
  });

  @override
  State<AuditHistoryModal> createState() => _AuditHistoryModalState();
}

class _AuditHistoryModalState extends State<AuditHistoryModal> {
  final PageController _pageController = PageController();

  String? _selectedYear;
  String? _selectedMonth;
  String? _selectedDate;

  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      widget.fetchHistory();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goTo(int idx) async {
    if (!mounted) return;
    setState(() {
      _pageIndex = idx;
    });
    await _pageController.animateToPage(
      idx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _goBack() async {
    if (_pageIndex == 0) return;
    if (_pageIndex == 3) {
      setState(() {
        _selectedDate = null;
      });
      await _goTo(2);
      return;
    }
    if (_pageIndex == 2) {
      setState(() {
        _selectedMonth = null;
        _selectedDate = null;
      });
      await _goTo(1);
      return;
    }
    if (_pageIndex == 1) {
      setState(() {
        _selectedYear = null;
        _selectedMonth = null;
        _selectedDate = null;
      });
      await _goTo(0);
      return;
    }
  }

  List<String> historyYears() =>
      widget.modelHistory?.history.map((y) => y.year).toList(growable: false) ?? const [];

  int historyCountForYear(String year) {
    try {
      return widget.modelHistory?.history.where((y) => y.year == year).firstOrNull?.totalEntries ?? 0;
    }
    catch (_) {
      return 0;
    }
  }

  List<String> historyMonths() {
    try {
      return widget.modelHistory?.history.where((y) => y.year == _selectedYear)
          .firstOrNull?.months.map((m) => m.month)
          .toList(growable: false) ?? const [];
    }
    catch (_) {
      return const [];
    }
  }

  int historyCountForMonth(String month) {
    try {
      final year = widget.modelHistory?.history.where((yy) => yy.year == _selectedYear).firstOrNull;
      return year?.months.where((m) => m.month == month)
          .firstOrNull?.totalEntries ?? 0;
    } catch (_) { return 0; }
  }

  List<String> historyDates() {
    try {
      final year = widget.modelHistory?.history.where((yy) => yy.year == _selectedYear).firstOrNull;
      return year?.months.where((mm) => mm.month == _selectedMonth)
          .firstOrNull?.dates.map((d) => d.date)
          .toList(growable: false) ?? const [];
    } catch (_) { return const []; }
  }

  int historyCountForDate(String date) {
    try {
      final year = widget.modelHistory?.history.where((yy) => yy.year == _selectedYear).firstOrNull;
      final month = year?.months.where((mm) => mm.month == _selectedMonth).firstOrNull;
      return month?.dates.where((dd) => dd.date == date).firstOrNull?.entries.length ?? 0;
    } catch (_) { return 0; }
  }

  List<AuditHistoryEntry> historyEntries() {
    try {
      final y = widget.modelHistory?.history.where((yy) => yy.year == _selectedYear).firstOrNull;
      final m = y?.months.where((mm) => mm.month == _selectedMonth).firstOrNull;
      return m?.dates.where((dd) => dd.date == _selectedDate).firstOrNull?.entries ?? const [];
    } catch (_) { return const []; }
  }

  String _pageTitle({required String model}) {
    final modelName = model;
    return switch (_pageIndex) {
      0 => 'History - $modelName',
      1 => 'Year: ${_selectedYear ?? ''}',
      2 => 'Month: ${_selectedMonth ?? ''}',
      _ => 'Date: ${_selectedDateLabel()}',
    };
  }

  String _selectedDateLabel() {
    final y = _selectedYear;
    final m = _selectedMonth;
    final d = _selectedDate;
    if (y == null || m == null || d == null) return '';
    return '$m $d, $y';
  }

  Widget _pill(BuildContext context, {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: ShapeDecoration(
        color: color.withAlpha(40),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.modelHistory;
    final status = widget.status;
    const String fallbackModelName = "Audit Model";

    final title = _pageTitle(model: history?.modelName ?? fallbackModelName);
    final totalChanges = history?.totalChanges;
    final totalInstancesAffected = history?.totalInstancesAffected;

    return PopScope(
      canPop: _pageIndex == 0,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && _pageIndex > 0) {
          await _goBack();
        }
      },
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
          child: _buildBody(
            context,
            title: title,
            modelName: history?.modelName ?? fallbackModelName,
            totalChanges: totalChanges,
            totalInstancesAffected: totalInstancesAffected,
            status: status,
            error: widget.error,
            onRefresh: () {
              widget.fetchHistory();
            },
            years: historyYears(),
            countForYear: historyCountForYear,
            months: historyMonths,
            countForMonth: historyCountForMonth,
            dates: historyDates,
            countForDate: historyCountForDate,
            entries: historyEntries,
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required String title,
    required String modelName,
    required int? totalChanges,
    required int? totalInstancesAffected,
    required DataUiStatus status,
    required String? error,
    required VoidCallback onRefresh,
    required List<String> years,
    required int Function(String year) countForYear,
    required List<String> Function() months,
    required int Function(String month) countForMonth,
    required List<String> Function() dates,
    required int Function(String date) countForDate,
    required List<AuditHistoryEntry> Function() entries,
  }) {
    return CustomScrollView(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.history_rounded,
          title: title,
          onClose: () {
            Navigator.pop(context);
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                if (_pageIndex > 0) ...[
                  Tooltip(
                    message: 'Go Back',
                    child: InkWell(
                      onTap: _goBack,
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Model: $modelName',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (totalChanges != null)
                            _pill(
                              context,
                              label: '$totalChanges Total Changes',
                              color: AppTheme.secondaryColor,
                            ),
                          if (totalInstancesAffected != null) ...[
                            const SizedBox(width: 6),
                            _pill(
                              context,
                              label: '$totalInstancesAffected Instances Affected',
                              color: AppTheme.primaryColor,
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          child: status == DataUiStatus.loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : status == DataUiStatus.error
                  ? Center(child: Text(error ?? 'Failed to load history'))
                  : status == DataUiStatus.empty
                      ? const Center(child: Text('No history found'))
                      : PageView(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            _YearsPage(
                              years: years,
                              countForYear: countForYear,
                              onSelect: (y) async {
                                setState(() {
                                  _selectedYear = y;
                                  _selectedMonth = null;
                                  _selectedDate = null;
                                });
                                await _goTo(1);
                              },
                            ),
                            _MonthsPage(
                              year: _selectedYear,
                              months: _selectedYear == null ? const [] : months(),
                              countForMonth: (m) => _selectedYear == null ? 0 : countForMonth(m),
                              onSelect: (m) async {
                                setState(() {
                                  _selectedMonth = m;
                                  _selectedDate = null;
                                });
                                await _goTo(2);
                              },
                            ),
                            _DatesPage(
                              year: _selectedYear,
                              month: _selectedMonth,
                              dates: (_selectedYear == null || _selectedMonth == null)
                                  ? const []
                                  : dates(),
                              countForDate: (d) {
                                if (_selectedYear == null || _selectedMonth == null) return 0;
                                return countForDate(d);
                              },
                              onSelect: (d) async {
                                setState(() {
                                  _selectedDate = d;
                                });
                                await _goTo(3);
                              },
                            ),
                            _TimelinePage(
                              year: _selectedYear,
                              month: _selectedMonth,
                              date: _selectedDate,
                              entries: (_selectedYear == null || _selectedMonth == null || _selectedDate == null)
                                  ? const []
                                  : entries(),
                            ),
                          ],
                        ),
        ),
      ],
    );
  }
}

class _YearsPage extends StatelessWidget {
  final List<String> years;
  final int Function(String year) countForYear;
  final ValueChanged<String> onSelect;

  const _YearsPage({
    required this.years,
    required this.countForYear,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: years.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final y = years[i];
        final cnt = countForYear(y);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(y, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(y),
        );
      },
    );
  }
}

class _MonthsPage extends StatelessWidget {
  final String? year;
  final List<String> months;
  final int Function(String month) countForMonth;
  final ValueChanged<String> onSelect;

  const _MonthsPage({
    required this.year,
    required this.months,
    required this.countForMonth,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null) {
      return const Center(child: Text('Select a year'));
    }

    return ListView.separated(
      itemCount: months.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final m = months[i];
        final cnt = countForMonth(m);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(m, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(m),
        );
      },
    );
  }
}

class _DatesPage extends StatelessWidget {
  final String? year;
  final String? month;
  final List<String> dates;
  final int Function(String date) countForDate;
  final ValueChanged<String> onSelect;

  const _DatesPage({
    required this.year,
    required this.month,
    required this.dates,
    required this.countForDate,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null || month == null) {
      return const Center(child: Text('Select a month'));
    }

    return ListView.separated(
      itemCount: dates.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final d = dates[i];
        final cnt = countForDate(d);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.event_outlined),
          title: Text('$month $d, $year', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(d),
        );
      },
    );
  }
}

class _TimelinePage extends StatelessWidget {
  final String? year;
  final String? month;
  final String? date;
  final List<AuditHistoryEntry> entries;

  const _TimelinePage({
    required this.year,
    required this.month,
    required this.date,
    required this.entries,
  });

  Widget _changeItem(BuildContext context, AuditHistoryChange c) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    final valueStyle = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    final fieldName = c.fieldName ?? c.field ?? 'N/A';
    final oldValue = c.oldValue != null && c.oldValue?.isNotEmpty == true ? c.oldValue! : 'N/A';
    final newValue = c.newValue != null && c.newValue?.isNotEmpty == true ? c.newValue! : 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleValueText(
            title: 'Field: ',
            value: fieldName,
            style: labelStyle,
            valueStyle: valueStyle,
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'Old Value: ',
            value: oldValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: AppTheme.dangerColor),
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'New Value: ',
            value: newValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: Colors.green),
          ),

        ],
      ),
    );
  }

  Widget _changesTable(BuildContext context, List<AuditHistoryChange> changes) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: ShapeDecoration(
        color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: changes.isEmpty ?
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text('No field-level changes', style: Theme.of(context).textTheme.bodySmall),
      ) :
      ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: changes.length,
        itemBuilder: (context, index) {
          return _changeItem(context, changes[index]);
        },
        separatorBuilder: (context, index) => const Divider(height: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (year == null || month == null || date == null) {
      return const Center(child: Text('Select a date'));
    }

    if (entries.isEmpty) {
      return const Center(child: Text('No entries found for selected date'));
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final isLast = i == entries.length - 1;
        final actionString = e.actionDisplay ?? e.action ?? 'Action';
        final accent = resolveActionColor(resolveActionType(actionString));

        return TimelineEntry(
          nodeSize: 22,
          connectorThickness: 3,
          isLastEntry: isLast,
          color: Colors.blueGrey,
          expandedColor: accent,
          backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
          title: Row(
            children: [
              ActionBadge(
                type: ActionType.values.firstWhere((value) {
                  return value.name.toUpperCase() == e.action?.toUpperCase();
                }, orElse: () => ActionType.action),
              ),
              if(e.time != null)...[
                const SizedBox(width: 6),
                Text(
                  DateFormat('h:mm:ss a').format(
                    DateFormat('HH:mm:ss').tryParse(e.time ?? '') ?? DateTime.now(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],

            ],
          ),
          subtitle: e.performedBy != null ? RichText(
            text: TextSpan(
              text: 'Performed by: ',
              style: Theme.of(context).textTheme.bodySmall,
              children: [
                TextSpan(
                  text: e.performedBy,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                )
              ],
            ),
          ) : null,
          titleTrailing: CountBadge(type: CountType.field, count: e.changesCount ?? e.changesMade.length),
          body: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e.summary != null) ...[
                  Text(e.summary!, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                ],
                _changesTable(context, e.changesMade),
              ],
            ),
          ),
        );
      },
    );
  }
}