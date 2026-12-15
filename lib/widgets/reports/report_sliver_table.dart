import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reports/report_models.dart';
import '../../providers/common/paged_list.dart';
import '../general/infinite_scroll.dart';
import 'report_data_table.dart';

/// The detail table of a report as slivers: only the rows on screen are built,
/// the column names stay at the top, and the next page of [list] is read by the
/// `InfiniteScroll` around the page.
///
/// A sliver cannot sit in a sideways scroll view, so only the header is in one.
/// The rows follow its position and pass their sideways drags on to it.
class ReportSliverTable extends StatefulWidget {
  static const double maxWidth = 1400;

  final ReportSection section;
  final PagedList<Map<String, dynamic>> list;

  /// Keep the totals under the column names instead of after the last row, for
  /// a report too long to scroll to its end.
  final bool pinTotals;

  const ReportSliverTable({
    super.key,
    required this.section,
    required this.list,
    this.pinTotals = false,
  });

  @override
  State<ReportSliverTable> createState() => _ReportSliverTableState();
}

class _ReportSliverTableState extends State<ReportSliverTable> {
  final _horizontal = ScrollController();
  late ReportTableLayout _layout = _newLayout();
  ScrollHoldController? _hold;
  Drag? _drag;

  ReportTableLayout _newLayout() => ReportTableLayout(
    columns: widget.section.columns,
    rows: widget.list.items,
    serial: widget.section.serial,
  );

  @override
  void didUpdateWidget(ReportSliverTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_layout.rows, widget.list.items) ||
        !identical(oldWidget.section, widget.section)) {
      _layout = _newLayout();
    }
  }

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  // Dragging a row sideways moves the header's scroll view, with its own
  // physics, the same way that scroll view does it.

  void _onDragDown(DragDownDetails details) {
    if (!_horizontal.hasClients) return;
    _hold = _horizontal.position.hold(() => _hold = null);
  }

  void _onDragStart(DragStartDetails details) {
    if (!_horizontal.hasClients) return;
    _drag = _horizontal.position.drag(details, () => _drag = null);
  }

  void _onDragCancel() {
    _hold?.cancel();
    _drag?.cancel();
  }

  /// Shift and the wheel, or a sideways wheel.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_horizontal.hasClients) return;
    final delta = HardwareKeyboard.instance.isShiftPressed
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _horizontal.position.pointerScroll(delta),
    );
  }

  Widget _followHeader(Widget row) {
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        supportedDevices: ScrollConfiguration.of(context).dragDevices,
        onHorizontalDragDown: _onDragDown,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: (details) => _drag?.update(details),
        onHorizontalDragEnd: (details) => _drag?.end(details),
        onHorizontalDragCancel: _onDragCancel,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _horizontal,
            builder: (_, child) => Transform.translate(
              offset: Offset(
                _horizontal.hasClients && _horizontal.position.hasPixels
                    ? -_horizontal.offset
                    : 0,
                0,
              ),
              child: child,
            ),
            child: OverflowBox(
              alignment: Alignment.topLeft,
              fit: OverflowBoxFit.deferToChild,
              minWidth: _layout.width,
              maxWidth: _layout.width,
              child: row,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final section = widget.section;
    final background = Color.alphaBlend(
      theme.cardTheme.color ?? theme.colorScheme.surface,
      theme.colorScheme.surface,
    );
    final isEmpty = _layout.rows.isEmpty;
    final hasTotals = section.totals.isNotEmpty && !isEmpty;

    Widget totals() => _layout.totals(
      context,
      section.totals,
      resolved: section.resolvedTotals,
      complete: !widget.list.hasMore,
    );

    final table = [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            spacing: 8,
            children: [
              Icon(
                Icons.table_rows_outlined,
                size: 19,
                color: theme.colorScheme.primary,
              ),
              Expanded(
                child: Text(
                  section.header.isEmpty ? 'Details' : section.header,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (isEmpty || section.columns.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 32),
            child: Text(
              isEmpty
                  ? 'No records match the selected filters.'
                  : 'No columns available',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        )
      else ...[
        PinnedHeaderSliver(
          child: ColoredBox(
            color: background,
            child: Scrollbar(
              controller: _horizontal,
              thumbVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: SingleChildScrollView(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: _layout.width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _layout.header(context),
                      if (hasTotals && widget.pinTotals) totals(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: _layout.rows.length,
          itemBuilder: (context, index) =>
              _followHeader(_layout.row(context, index)),
        ),
        if (hasTotals && !widget.pinTotals)
          SliverToBoxAdapter(child: _followHeader(totals())),
        PagedListFooter(
          list: widget.list,
          loadedCount: _layout.recordCount,
          bottomPadding: 16,
        ),
      ],
    ];

    return SliverLayoutBuilder(
      builder: (context, constraints) => SliverPadding(
        padding: EdgeInsets.fromLTRB(
          16 + _margin(constraints.crossAxisExtent),
          0,
          16 + _margin(constraints.crossAxisExtent),
          16,
        ),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
          ),
          sliver: SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverMainAxisGroup(slivers: table),
          ),
        ),
      ),
    );
  }

  static double _margin(double width) =>
      math.max(0, (width - ReportSliverTable.maxWidth) / 2);
}
