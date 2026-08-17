import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/action_log_widgets.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../models/audit_history_models.dart';
import '../services/api_service.dart';
import '../utils/api_exception.dart';
import '../utils/color_utils.dart';
import '../utils/common_primitives.dart';
import '../widgets/general/modal_header_sliver_app_bar.dart';
import '../widgets/general/timeline_entry.dart';

/// Reusable feature-level audit history modal.
///
/// Use [AuditHistoryModal.endpoint] for the current backend convention,
/// where the modal fetches and manages its own cascading year -> month ->
/// date -> entries data from a `baseEndpoint` (called with no query params
/// for the years list, then `?year=$year`, `?year=$year&month=$month`, and
/// `?year=$year&month=$month&date=$date` as the user drills down).
///
/// The default constructor is the legacy, externally-driven mode (caller
/// fetches the whole year/month/date tree up front via its own
/// repository/provider and passes it in). It is kept only for screens not
/// yet migrated to the endpoint-based backend convention; new usages should
/// use [AuditHistoryModal.endpoint].
class AuditHistoryModal extends StatelessWidget {
  // Legacy (externally-driven) fields.
  final VoidCallback? fetchHistory;
  final AuditHistoryResponse? modelHistory;
  final DataUiStatus? status;
  final String? error;

  // Endpoint-driven (self-managed) fields.
  final String? baseEndpoint;
  final BackendSource backend;
  final String? fallbackModelName;

  const AuditHistoryModal({
    super.key,
    required VoidCallback this.fetchHistory,
    required this.modelHistory,
    required DataUiStatus this.status,
    required this.error,
  })  : baseEndpoint = null,
        backend = BackendSource.erp,
        fallbackModelName = null;

  const AuditHistoryModal.endpoint({
    super.key,
    required String this.baseEndpoint,
    this.backend = BackendSource.erp,
    this.fallbackModelName,
  })  : fetchHistory = null,
        modelHistory = null,
        status = null,
        error = null;

  @override
  Widget build(BuildContext context) {
    final endpoint = baseEndpoint;
    if (endpoint != null) {
      return _EndpointAuditHistoryModal(
        baseEndpoint: endpoint,
        backend: backend,
        fallbackModelName: fallbackModelName,
      );
    }
    return _LegacyAuditHistoryModal(
      fetchHistory: fetchHistory!,
      modelHistory: modelHistory,
      status: status!,
      error: error,
    );
  }
}

// ── Endpoint-driven (self-managed) implementation ──────────────────────────

class _EndpointAuditHistoryModal extends StatefulWidget {
  final String baseEndpoint;
  final BackendSource backend;
  final String? fallbackModelName;

  const _EndpointAuditHistoryModal({
    required this.baseEndpoint,
    required this.backend,
    this.fallbackModelName,
  });

  @override
  State<_EndpointAuditHistoryModal> createState() => _EndpointAuditHistoryModalState();
}

class _EndpointAuditHistoryModalState extends State<_EndpointAuditHistoryModal> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  String? _modelName;

  DataUiStatus _yearsStatus = DataUiStatus.initial;
  String? _yearsError;
  List<String> _years = const [];

  String? _selectedYear;
  DataUiStatus _monthsStatus = DataUiStatus.initial;
  String? _monthsError;
  List<AuditHistoryMonthOption> _months = const [];

  AuditHistoryMonthOption? _selectedMonth;
  DataUiStatus _datesStatus = DataUiStatus.initial;
  String? _datesError;
  List<String> _dates = const [];

  String? _selectedDate;
  DataUiStatus _entriesStatus = DataUiStatus.initial;
  String? _entriesError;
  List<AuditHistoryEntry> _entries = const [];
  int? _totalChanges;
  int? _totalInstancesAffected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchYears();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String get _resolvedModelName => _modelName ?? widget.fallbackModelName ?? 'Audit Model';

  Map<String, dynamic>? _buildQueryParams() {
    final year = _selectedYear;
    final month = _selectedMonth;
    final date = _selectedDate;
    if (year == null) return null;

    final params = <String, dynamic>{'year': year};
    if (month == null) return params;
    params['month'] = month.month;
    if (date == null) return params;
    params['date'] = date;
    return params;
  }

  Future<AuditHistoryLevelResponse> _fetchLevel() async {
    final apiService = context.read<ApiService>();
    final response = await apiService.get(
      widget.baseEndpoint,
      queryParams: _buildQueryParams(),
      requiresAuth: true,
      backend: widget.backend,
    );
    final decoded = apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AuditHistoryLevelResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<void> _fetchYears() async {
    setState(() {
      _yearsStatus = DataUiStatus.loading;
      _yearsError = null;
    });
    try {
      final resp = await _fetchLevel();
      if (!mounted) return;
      setState(() {
        _modelName = resp.modelName ?? _modelName;
        _years = resp.years;
        _yearsStatus = resp.years.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _yearsStatus = DataUiStatus.error;
        _yearsError = e.message ?? 'Failed to load history';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yearsStatus = DataUiStatus.error;
        _yearsError = 'Network error. Please check your connection and try again.';
      });
    }
  }

  Future<void> _fetchMonths() async {
    setState(() {
      _monthsStatus = DataUiStatus.loading;
      _monthsError = null;
    });
    try {
      final resp = await _fetchLevel();
      if (!mounted) return;
      setState(() {
        _months = resp.months;
        _monthsStatus = resp.months.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _monthsStatus = DataUiStatus.error;
        _monthsError = e.message ?? 'Failed to load history';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _monthsStatus = DataUiStatus.error;
        _monthsError = 'Network error. Please check your connection and try again.';
      });
    }
  }

  Future<void> _fetchDates() async {
    setState(() {
      _datesStatus = DataUiStatus.loading;
      _datesError = null;
    });
    try {
      final resp = await _fetchLevel();
      if (!mounted) return;
      setState(() {
        _dates = resp.dates;
        _datesStatus = resp.dates.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _datesStatus = DataUiStatus.error;
        _datesError = e.message ?? 'Failed to load history';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _datesStatus = DataUiStatus.error;
        _datesError = 'Network error. Please check your connection and try again.';
      });
    }
  }

  Future<void> _fetchEntries() async {
    setState(() {
      _entriesStatus = DataUiStatus.loading;
      _entriesError = null;
    });
    try {
      final resp = await _fetchLevel();
      if (!mounted) return;
      setState(() {
        _entries = resp.history;
        _totalChanges = resp.totalChanges;
        _totalInstancesAffected = resp.totalInstancesAffected;
        _entriesStatus = resp.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _entriesStatus = DataUiStatus.error;
        _entriesError = e.message ?? 'Failed to load history';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _entriesStatus = DataUiStatus.error;
        _entriesError = 'Network error. Please check your connection and try again.';
      });
    }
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

  Future<void> _selectYear(String year) async {
    setState(() {
      _selectedYear = year;
      _selectedMonth = null;
      _selectedDate = null;
      _months = const [];
      _dates = const [];
      _entries = const [];
      _monthsStatus = DataUiStatus.initial;
    });
    await _goTo(1);
    await _fetchMonths();
  }

  Future<void> _selectMonth(AuditHistoryMonthOption month) async {
    setState(() {
      _selectedMonth = month;
      _selectedDate = null;
      _dates = const [];
      _entries = const [];
      _datesStatus = DataUiStatus.initial;
    });
    await _goTo(2);
    await _fetchDates();
  }

  Future<void> _selectDate(String date) async {
    setState(() {
      _selectedDate = date;
      _entriesStatus = DataUiStatus.initial;
    });
    await _goTo(3);
    await _fetchEntries();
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

  Future<void> _refreshCurrentPage() async {
    switch (_pageIndex) {
      case 0:
        await _fetchYears();
        break;
      case 1:
        await _fetchMonths();
        break;
      case 2:
        await _fetchDates();
        break;
      default:
        await _fetchEntries();
    }
  }

  String _pageTitle() {
    return switch (_pageIndex) {
      0 => 'History - $_resolvedModelName',
      1 => 'Year: ${_selectedYear ?? ''}',
      2 => 'Month: ${_selectedMonth?.monthName ?? ''}',
      _ => 'Date: ${_selectedDateLabel()}',
    };
  }

  String _selectedDateLabel() {
    final y = _selectedYear;
    final m = _selectedMonth?.monthName;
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
          child: _buildBody(context),
        ),
      ),
    );
  }

  Widget _statusScaffold({
    required DataUiStatus status,
    required String? error,
    required VoidCallback onRetry,
    required Widget child,
  }) {
    if (status == DataUiStatus.loading || status == DataUiStatus.initial) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (status == DataUiStatus.error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error ?? 'Failed to load history'),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (status == DataUiStatus.empty) {
      return const Center(child: Text('No history found'));
    }
    return child;
  }

  Widget _buildBody(BuildContext context) {
    return CustomScrollView(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.history_rounded,
          title: _pageTitle(),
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
                        'Model: $_resolvedModelName',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      if (_pageIndex == 3 && (_totalChanges != null || _totalInstancesAffected != null)) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (_totalChanges != null)
                              _pill(
                                context,
                                label: '$_totalChanges Total Changes',
                                color: AppTheme.secondaryColor,
                              ),
                            if (_totalInstancesAffected != null)
                              _pill(
                                context,
                                label: '$_totalInstancesAffected Instances Affected',
                                color: AppTheme.primaryColor,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _refreshCurrentPage,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _statusScaffold(
                status: _yearsStatus,
                error: _yearsError,
                onRetry: _fetchYears,
                child: _EndpointYearsPage(
                  years: _years,
                  onSelect: _selectYear,
                ),
              ),
              _statusScaffold(
                status: _monthsStatus,
                error: _monthsError,
                onRetry: _fetchMonths,
                child: _EndpointMonthsPage(
                  year: _selectedYear,
                  months: _months,
                  onSelect: _selectMonth,
                ),
              ),
              _statusScaffold(
                status: _datesStatus,
                error: _datesError,
                onRetry: _fetchDates,
                child: _EndpointDatesPage(
                  year: _selectedYear,
                  month: _selectedMonth,
                  dates: _dates,
                  onSelect: _selectDate,
                ),
              ),
              _statusScaffold(
                status: _entriesStatus,
                error: _entriesError,
                onRetry: _fetchEntries,
                child: _EndpointTimelinePage(
                  year: _selectedYear,
                  month: _selectedMonth,
                  date: _selectedDate,
                  entries: _entries,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EndpointYearsPage extends StatelessWidget {
  final List<String> years;
  final ValueChanged<String> onSelect;

  const _EndpointYearsPage({
    required this.years,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: years.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final y = years[i];
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(y, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => onSelect(y),
        );
      },
    );
  }
}

class _EndpointMonthsPage extends StatelessWidget {
  final String? year;
  final List<AuditHistoryMonthOption> months;
  final ValueChanged<AuditHistoryMonthOption> onSelect;

  const _EndpointMonthsPage({
    required this.year,
    required this.months,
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
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(m.monthName, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => onSelect(m),
        );
      },
    );
  }
}

class _EndpointDatesPage extends StatelessWidget {
  final String? year;
  final AuditHistoryMonthOption? month;
  final List<String> dates;
  final ValueChanged<String> onSelect;

  const _EndpointDatesPage({
    required this.year,
    required this.month,
    required this.dates,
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
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.event_outlined),
          title: Text('${month!.monthName} $d, $year', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => onSelect(d),
        );
      },
    );
  }
}

class _EndpointTimelinePage extends StatelessWidget {
  final String? year;
  final AuditHistoryMonthOption? month;
  final String? date;
  final List<AuditHistoryEntry> entries;

  const _EndpointTimelinePage({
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

// ── Legacy (externally-driven) implementation ───────────────────────────────
//
// Kept as-is for screens not yet migrated to the endpoint-based backend
// convention. Prefer AuditHistoryModal.endpoint for new usages.

class _LegacyAuditHistoryModal extends StatefulWidget {
  final VoidCallback fetchHistory;
  final AuditHistoryResponse? modelHistory;
  final DataUiStatus status;
  final String? error;

  const _LegacyAuditHistoryModal({
    required this.fetchHistory,
    required this.modelHistory,
    required this.status,
    required this.error,
  });

  @override
  State<_LegacyAuditHistoryModal> createState() => _LegacyAuditHistoryModalState();
}

class _LegacyAuditHistoryModalState extends State<_LegacyAuditHistoryModal> {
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
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (totalChanges != null)
                            _pill(
                              context,
                              label: '$totalChanges Total Changes',
                              color: AppTheme.secondaryColor,
                            ),
                          if (totalInstancesAffected != null) ...[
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
                            _LegacyYearsPage(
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
                            _LegacyMonthsPage(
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
                            _LegacyDatesPage(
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
                            _LegacyTimelinePage(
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

class _LegacyYearsPage extends StatelessWidget {
  final List<String> years;
  final int Function(String year) countForYear;
  final ValueChanged<String> onSelect;

  const _LegacyYearsPage({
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

class _LegacyMonthsPage extends StatelessWidget {
  final String? year;
  final List<String> months;
  final int Function(String month) countForMonth;
  final ValueChanged<String> onSelect;

  const _LegacyMonthsPage({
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

class _LegacyDatesPage extends StatelessWidget {
  final String? year;
  final String? month;
  final List<String> dates;
  final int Function(String date) countForDate;
  final ValueChanged<String> onSelect;

  const _LegacyDatesPage({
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

class _LegacyTimelinePage extends StatelessWidget {
  final String? year;
  final String? month;
  final String? date;
  final List<AuditHistoryEntry> entries;

  const _LegacyTimelinePage({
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
