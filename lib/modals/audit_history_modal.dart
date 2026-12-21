import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../models/audit_history_models.dart';
import '../services/api_service.dart';
import '../utils/api_exception.dart';
import '../utils/color_utils.dart';
import '../utils/common_primitives.dart';
import '../widgets/general/audit_history_timeline_list.dart';

/// Reusable feature-level audit history modal.
///
/// Fetches and manages its own cascading year -> month -> date -> entries
/// data from a `baseEndpoint` (called with no query params for the years
/// list, then `year`, `year`+`month`, and `year`+`month`+`date` as query
/// params as the user drills down). Also supports `search`, `start_date`,
/// and `end_date` query params (applied at every level), plus any fixed
/// [extraQueryParams] the caller needs merged into every request (e.g. a
/// company scope).
class AuditHistoryModal extends StatelessWidget {
  final String baseEndpoint;
  final BackendSource backend;
  final String? fallbackModelName;
  final Map<String, dynamic>? extraQueryParams;

  const AuditHistoryModal({
    super.key,
    required this.baseEndpoint,
    this.backend = BackendSource.erp,
    this.fallbackModelName,
    this.extraQueryParams,
  });

  @override
  Widget build(BuildContext context) {
    return _EndpointAuditHistoryModal(
      baseEndpoint: baseEndpoint,
      backend: backend,
      fallbackModelName: fallbackModelName,
      extraQueryParams: extraQueryParams,
    );
  }
}

// ── Endpoint-driven (self-managed) implementation ──────────────────────────

class _EndpointAuditHistoryModal extends StatefulWidget {
  final String baseEndpoint;
  final BackendSource backend;
  final String? fallbackModelName;
  final Map<String, dynamic>? extraQueryParams;

  const _EndpointAuditHistoryModal({
    required this.baseEndpoint,
    required this.backend,
    this.fallbackModelName,
    this.extraQueryParams,
  });

  @override
  State<_EndpointAuditHistoryModal> createState() => _EndpointAuditHistoryModalState();
}

/// Wraps [child] in a [RefreshIndicator] backed by an always-scrollable
/// filler, so pull-to-refresh works even on non-scrollable content (loading
/// spinners, error/empty states).
Widget _refreshableFiller({required Future<void> Function() onRefresh, required Widget child}) {
  return RefreshIndicator(
    onRefresh: onRefresh,
    child: LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        ],
      ),
    ),
  );
}

Widget _historyPill(BuildContext context, {required String label, required Color color}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: ShapeDecoration(
      color: color.withAlpha(40),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class _EndpointAuditHistoryModalState extends State<_EndpointAuditHistoryModal> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  String? _modelName;

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  Timer? _searchDebounce;
  DateTime? _startDate;
  DateTime? _endDate;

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
    _searchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  String get _resolvedModelName => _modelName ?? widget.fallbackModelName ?? 'Audit Model';

  Map<String, dynamic>? _buildQueryParams() {
    final params = <String, dynamic>{};
    final extra = widget.extraQueryParams;
    if (extra != null) params.addAll(extra);

    final search = _searchController.text.trim();
    if (search.isNotEmpty) params['search'] = search;
    if (_startDate != null) params['start_date'] = DateFormat('yyyy-MM-dd').format(_startDate!);
    if (_endDate != null) params['end_date'] = DateFormat('yyyy-MM-dd').format(_endDate!);

    final year = _selectedYear;
    final month = _selectedMonth;
    final date = _selectedDate;
    if (year != null) {
      params['year'] = year;
      if (month != null) {
        params['month'] = month.month;
        if (date != null) params['date'] = date;
      }
    }

    return params.isEmpty ? null : params;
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
    if (!mounted) return;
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
    if (!mounted) return;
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
    if (!mounted) return;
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
        _totalChanges = null;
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

  Future<void> _jumpTo(int targetPage) async {
    while (mounted && _pageIndex > targetPage) {
      await _goBack();
    }
  }

  Future<void> _applyFilters() async {
    _searchDebounce?.cancel();
    setState(() {
      _selectedYear = null;
      _selectedMonth = null;
      _selectedDate = null;
      _months = const [];
      _dates = const [];
      _entries = const [];
      _yearsStatus = DataUiStatus.initial;
    });
    if (_pageIndex != 0) {
      await _goTo(0);
    }
    await _fetchYears();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {}); // update clear-button + filter chip immediately
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _applyFilters();
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    setState(() {
      _searchController.clear();
    });
    _applyFilters();
  }

  void _applyStartDate(DateTime picked) {
    setState(() {
      _startDate = picked;
      _startDateController.text = DateFormat('yyyy-MM-dd').format(picked);
    });
    _applyFilters();
  }

  void _applyEndDate(DateTime picked) {
    setState(() {
      _endDate = picked;
      _endDateController.text = DateFormat('yyyy-MM-dd').format(picked);
    });
    _applyFilters();
  }

  void _clearStartDate() {
    setState(() {
      _startDate = null;
      _startDateController.clear();
    });
    _applyFilters();
  }

  void _clearEndDate() {
    setState(() {
      _endDate = null;
      _endDateController.clear();
    });
    _applyFilters();
  }

  void _resetDateFilters() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _startDateController.clear();
      _endDateController.clear();
    });
    _applyFilters();
  }

  Future<void> _openDateFilterDialog() async {
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Filter by Date'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextFormField(
                    controller: _startDateController,
                    label: 'Start Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    isDense: true,
                    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                    onTap: () async {
                      final picked = await showAppDatePicker(
                        context: dialogContext,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        _applyStartDate(picked);
                        setDialogState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomTextFormField(
                    controller: _endDateController,
                    label: 'End Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    isDense: true,
                    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                    onTap: () async {
                      final picked = await showAppDatePicker(
                        context: dialogContext,
                        initialDate: _endDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        _applyEndDate(picked);
                        setDialogState(() {});
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _resetDateFilters();
                    setDialogState(() {});
                  },
                  child: const Text('Reset'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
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
        child: _buildBody(context),
      ),
    );
  }

  Widget _searchField(BuildContext context) {
    final hasDateFilter = _startDate != null || _endDate != null;
    return CustomTextFormField(
      controller: _searchController,
      hint: 'Search by User, Summary, IP Address, Values...',
      isDense: true,
      prefixIcon: const Icon(Icons.search_rounded),
      onChanged: (v) => _onSearchChanged(v ?? ''),
      suffix: _searchController.text.isNotEmpty ? IconButton(
        onPressed: _clearSearch,
        tooltip: 'Clear search',
        icon: const Icon(Icons.close_rounded),
      ) : null,
      suffixIcon: IconButton(
        onPressed: _openDateFilterDialog,
        tooltip: 'Filter by date',
        icon: Badge(
          isLabelVisible: hasDateFilter,
          label: Text('${(_startDate != null ? 1 : 0) + (_endDate != null ? 1 : 0)}'),
          child: const Icon(
            Icons.filter_alt_rounded,
          ),
        ),
      ),
    );
  }

  Widget _filterChipsRow(BuildContext context) {
    final chips = <Widget>[];
    final search = _searchController.text.trim();
    if (search.isNotEmpty) {
      chips.add(_FilterChip(label: 'Search: $search', onClear: _clearSearch));
    }
    if (_startDate != null) {
      chips.add(_FilterChip(label: 'From: ${_startDateController.text}', onClear: _clearStartDate));
    }
    if (_endDate != null) {
      chips.add(_FilterChip(label: 'To: ${_endDateController.text}', onClear: _clearEndDate));
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(spacing: 6, runSpacing: 6, children: chips),
    );
  }

  Widget _breadcrumbSeparator(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Icon(Icons.chevron_right_rounded, size: 16, color: Theme.of(context).hintColor),
    );
  }

  Widget _breadcrumbCrumb(BuildContext context, {required String label, VoidCallback? onTap}) {
    final text = Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: onTap != null ? AppTheme.primaryColor : Theme.of(context).textTheme.bodyMedium?.color,
        fontWeight: FontWeight.bold,
      ),
    );
    if (onTap == null) {
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), child: text);
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), child: text),
    );
  }

  Widget _breadcrumbRow(BuildContext context) {
    final year = _selectedYear;
    final month = _selectedMonth;
    final date = _selectedDate;
    if (year == null) return const SizedBox.shrink();

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: () => _jumpTo(0),
          borderRadius: BorderRadius.circular(6),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Icon(Icons.home_rounded, size: 16, color: AppTheme.primaryColor),
          ),
        ),
        _breadcrumbSeparator(context),
        // Tapping a crumb goes to the list of items *within* it (year ->
        // months, month -> dates). The date crumb has no deeper list, so
        // it's not tappable; use the home icon to get back to years.
        _breadcrumbCrumb(context, label: year, onTap: () => _jumpTo(1)),
        if (month != null) ...[
          _breadcrumbSeparator(context),
          _breadcrumbCrumb(context, label: month.monthName, onTap: () => _jumpTo(2)),
        ],
        if (date != null) ...[
          _breadcrumbSeparator(context),
          _breadcrumbCrumb(context, label: date),
        ],
      ],
    );
  }

  Widget _statusScaffold({
    required DataUiStatus status,
    required String? error,
    required VoidCallback onRetry,
    required Future<void> Function() onRefresh,
    required Widget child,
  }) {
    if (status == DataUiStatus.loading || status == DataUiStatus.initial) {
      return _refreshableFiller(
        onRefresh: onRefresh,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (status == DataUiStatus.error) {
      return _refreshableFiller(
        onRefresh: onRefresh,
        child: Center(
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
        ),
      );
    }
    if (status == DataUiStatus.empty) {
      return _refreshableFiller(
        onRefresh: onRefresh,
        child: const Center(child: Text('No history found')),
      );
    }
    return child;
  }

  Widget _buildBody(BuildContext context) {
    String title = 'Audit Trail History';
    TextStyle? titleStyle = title.length > 18
        ? Theme.of(context).textTheme.bodyMedium
        : title.length > 12 && title.length <= 18
        ? Theme.of(context).textTheme.bodyLarge
        : Theme.of(context).textTheme.titleSmall;
    double appBarExtraHeight = 12;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        toolbarHeight: kToolbarHeight + appBarExtraHeight,
        backgroundColor: Colors.transparent,
        titleTextStyle: titleStyle,
        titleSpacing: 0,
        automaticallyImplyLeading: false,
        leading: _pageIndex > 0
            ? IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _goBack,
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : const Icon(Icons.history),
        title: Padding(
          padding: EdgeInsets.only(top: appBarExtraHeight/2),
          child: Wrap(
            // crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(title),
              OutlinedChip(
                label: _resolvedModelName,
                color: Colors.blueGrey,
                fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                borderRadius: 6,
              )
            ],
          ),
        ),
        actions: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.pop(context),
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
          )
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _searchField(context),
          )
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _filterChipsRow(context),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(left: 16, right: 16, top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _breadcrumbRow(context),
                if (_pageIndex == 3 && _totalChanges != null)...[
                  _historyPill(context, label: '$_totalChanges Records', color: AppTheme.secondaryColor),
                ],
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _statusScaffold(
                  status: _yearsStatus,
                  error: _yearsError,
                  onRetry: _fetchYears,
                  onRefresh: _fetchYears,
                  child: _EndpointYearsPage(
                    years: _years,
                    onSelect: _selectYear,
                    onRefresh: _fetchYears,
                  ),
                ),
                _statusScaffold(
                  status: _monthsStatus,
                  error: _monthsError,
                  onRetry: _fetchMonths,
                  onRefresh: _fetchMonths,
                  child: _EndpointMonthsPage(
                    year: _selectedYear,
                    months: _months,
                    onSelect: _selectMonth,
                    onRefresh: _fetchMonths,
                  ),
                ),
                _statusScaffold(
                  status: _datesStatus,
                  error: _datesError,
                  onRetry: _fetchDates,
                  onRefresh: _fetchDates,
                  child: _EndpointDatesPage(
                    year: _selectedYear,
                    month: _selectedMonth,
                    dates: _dates,
                    onSelect: _selectDate,
                    onRefresh: _fetchDates,
                  ),
                ),
                _statusScaffold(
                  status: _entriesStatus,
                  error: _entriesError,
                  onRetry: _fetchEntries,
                  onRefresh: _fetchEntries,
                  child: _EndpointTimelinePage(
                    entries: _entries,
                    onRefresh: _fetchEntries,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const _FilterChip({required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) {
    const color = AppTheme.secondaryColor;
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 4, top: 2, bottom: 2),
      decoration: ShapeDecoration(
        color: color.withAlpha(40),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
              fontWeight: FontWeight.bold,
            ),
          ),
          InkWell(
            onTap: onClear,
            customBorder: const CircleBorder(),
            child: const Padding(
              padding: EdgeInsets.all(3),
              child: Icon(Icons.close_rounded, size: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _EndpointYearsPage extends StatelessWidget {
  final List<String> years;
  final ValueChanged<String> onSelect;
  final Future<void> Function() onRefresh;

  const _EndpointYearsPage({
    required this.years,
    required this.onSelect,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
      ),
    );
  }
}

class _EndpointMonthsPage extends StatelessWidget {
  final String? year;
  final List<AuditHistoryMonthOption> months;
  final ValueChanged<AuditHistoryMonthOption> onSelect;
  final Future<void> Function() onRefresh;

  const _EndpointMonthsPage({
    required this.year,
    required this.months,
    required this.onSelect,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null) {
      return const Center(child: Text('Select a year'));
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
      ),
    );
  }
}

class _EndpointDatesPage extends StatelessWidget {
  final String? year;
  final AuditHistoryMonthOption? month;
  final List<String> dates;
  final ValueChanged<String> onSelect;
  final Future<void> Function() onRefresh;

  const _EndpointDatesPage({
    required this.year,
    required this.month,
    required this.dates,
    required this.onSelect,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null || month == null) {
      return const Center(child: Text('Select a month'));
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
      ),
    );
  }
}

class _EndpointTimelinePage extends StatelessWidget {
  final List<AuditHistoryEntry> entries;
  final Future<void> Function() onRefresh;

  const _EndpointTimelinePage({
    required this.entries,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return _refreshableFiller(
        onRefresh: onRefresh,
        child: const Center(child: Text('No entries found for selected date')),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: AuditHistoryTimelineList(
        items: entries.map(AuditHistoryTimelineItem.fromEntry).toList(growable: false),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
      ),
    );
  }
}
