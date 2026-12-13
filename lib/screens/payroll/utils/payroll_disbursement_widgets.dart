import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/pagination_navigation_widget.dart';
import 'payroll_disbursement_utils.dart';

/// How far a run's disbursement has got, as one stacked bar.
///
/// Paid is everything that has left, part-payments included; held is what HR
/// has stopped; the remainder is still to pay. Amounts, not head-counts: a run
/// with one large salary held is not "95% done" because nineteen of twenty
/// people were paid.
class PayrollProgressSummary extends StatelessWidget {
  final double netTotal;
  final double paidTotal;
  final double heldAmount;
  final int partialCount;
  final int heldCount;

  /// A queue row: a thin bar and one line, no legend.
  final bool compact;

  const PayrollProgressSummary({
    super.key,
    required this.netTotal,
    required this.paidTotal,
    this.heldAmount = 0,
    this.partialCount = 0,
    this.heldCount = 0,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = (netTotal - paidTotal - heldAmount).clamp(0, netTotal);
    final percent = netTotal > 0
        ? (paidTotal / netTotal * 100).clamp(0, 100)
        : 0;
    final labelStyle = Theme.of(context).textTheme.labelLarge;

    final notes = [
      if (partialCount > 0) '$partialCount part-paid',
      if (heldCount > 0) '$heldCount on hold',
    ];

    final data = [
      ChartDataPoint(name: 'Paid', value: paidTotal, color: Colors.green),
      ChartDataPoint(
        name: 'On hold',
        value: heldAmount,
        color: AppTheme.dangerColor,
      ),
      ChartDataPoint(
        name: 'Still to pay',
        value: remaining,
        color: AppTheme.primaryColor,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        [paidTotal, heldAmount, remaining].where((e) => e > 0).isNotEmpty ?
        AppStackedBarChart(
          fallbackColor: Colors.grey,
          height: compact ? 20 : 34,
          barHeight: compact ? 10 : 16,
          showLegend: !compact,
          forceEmpty: false,
          // emptyLabel: 'Nothing to pay',
          valueFormatter: (v) => payrollMoney(v),
          data: data,
        ) : Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: 0,
                minHeight: 10,
                // color: Colors.blueGrey,
                // backgroundColor: Colors.blueGrey,
              ),

              if (!compact)...[
                ChartLegend(
                    data: data,
                    fallbackColor: Colors.grey,
                    valueFormatter:  (v) => payrollMoney(v)
                )
              ],
            ],
          ),
        ),
        if (!compact) const SizedBox(height: 6,),
        Text(
          [
            [paidTotal, heldAmount, remaining].where((e) => e > 0).isNotEmpty
                ? '${percent.toStringAsFixed(0)}% paid'
                : 'Nothing to pay',
            ...notes
          ].join('  •  '),
          style: labelStyle,
        ),
      ],
    );
  }
}

/// A list's search field with an optional filter button (§7 → List tab): the
/// clear button first, then the permanent filter icon, which carries a badge
/// with the number of filters in force. Debounced at 800ms like every search
/// box in the app. Owns its own controller, so it survives the host rebuilding.
class PayrollSearchBar extends StatefulWidget {
  final String hint;
  final String initialText;
  final ValueChanged<String> onSearch;
  final VoidCallback? onFilter;
  final int filterCount;
  final String filterTooltip;
  final EdgeInsetsGeometry padding;

  const PayrollSearchBar({
    super.key,
    required this.hint,
    required this.onSearch,
    this.initialText = '',
    this.onFilter,
    this.filterCount = 0,
    this.filterTooltip = 'Filters',
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 4),
  });

  @override
  State<PayrollSearchBar> createState() => _PayrollSearchBarState();
}

class _PayrollSearchBarState extends State<PayrollSearchBar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) widget.onSearch(value);
    });
    setState(() {});
  }

  void _clear() {
    _controller.clear();
    _debounce?.cancel();
    setState(() {});
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: CustomTextFormField(
        controller: _controller,
        hint: widget.hint,
        isDense: true,
        prefixIcon: const Icon(Icons.search_rounded),
        suffix: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_controller.text.isNotEmpty)
              IconButton(
                tooltip: 'Clear search',
                onPressed: _clear,
                icon: const Icon(Icons.close_rounded),
              ),
            if (widget.onFilter != null)
              IconButton(
                tooltip: widget.filterTooltip,
                onPressed: widget.onFilter,
                icon: Badge(
                  isLabelVisible: widget.filterCount > 0,
                  label: Text('${widget.filterCount}'),
                  child: const Icon(Icons.filter_alt_rounded),
                ),
              ),
          ],
        ),
        onChanged: (v) => _changed(v ?? ''),
        maxLines: 1,
      ),
    );
  }
}

/// [PaginationNavigationWidget] over the page position a
/// [PayrollPagedList] keeps, so a tab wires five callbacks once.
class PayrollPageBar extends StatefulWidget {
  final int currentPage;
  final int totalPages;
  final int pageSize;
  final bool isLoading;
  final ValueChanged<int> onGoToPage;
  final ValueChanged<int> onPageSizeChanged;

  const PayrollPageBar({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.pageSize,
    required this.isLoading,
    required this.onGoToPage,
    required this.onPageSizeChanged,
  });

  @override
  State<PayrollPageBar> createState() => _PayrollPageBarState();
}

class _PayrollPageBarState extends State<PayrollPageBar> {
  final TextEditingController _jump = TextEditingController();

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PaginationNavigationWidget(
      currentPage: widget.currentPage,
      totalPages: widget.totalPages,
      pageSize: widget.pageSize,
      canGoPrevious: widget.currentPage > 1,
      canGoNext: widget.currentPage < widget.totalPages,
      onPrevious: () => widget.onGoToPage(widget.currentPage - 1),
      onNext: () => widget.onGoToPage(widget.currentPage + 1),
      onFirst: () => widget.onGoToPage(1),
      onLast: () => widget.onGoToPage(widget.totalPages),
      jumpToPage: widget.onGoToPage,
      onPageSizeChanged: widget.onPageSizeChanged,
      isLoading: widget.isLoading,
      jumpController: _jump,
    );
  }
}

/// A centred icon + title + message that fills the rest of a scroll view: the
/// empty / error / no-result state of a list. [action] sits under the message.
class PayrollListMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const PayrollListMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 60),
              const SizedBox(height: 12),
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A rounded tinted note — the info / warning banners of the pages and forms.
class PayrollNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const PayrollNote({
    super.key,
    required this.icon,
    required this.text,
    this.color = Colors.blueGrey,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(icon, size: 18, color: color),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

/// A bottom sheet's label–value list, scrolling when it is taller than the
/// sheet.
class PayrollFactSheet extends StatelessWidget {
  final String title;
  final Map<String, String> facts;

  const PayrollFactSheet({super.key, required this.title, required this.facts});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(title, style: text.titleMedium),
          for (final fact in facts.entries)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Expanded(child: Text(fact.key, style: text.bodySmall)),
                Expanded(
                  child: Text(
                    fact.value,
                    style: text.bodyMedium,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
