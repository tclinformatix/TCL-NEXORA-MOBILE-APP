import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_records_models.dart';
import '../../../providers/payrollProviders/payroll_run_records_provider.dart';
import '../../../theme/app_theme.dart';

/// What the row's buttons do; the screen owns the dialogs behind them.
class PayrollSheetActions {
  final void Function(PayrollSheetRecord row) onLineItems;
  final void Function(PayrollSheetRecord row) onOutstanding;
  final void Function(PayrollSheetRecord row) onRecalculate;
  final void Function(PayrollSheetRecord row) onDelete;
  final void Function(PayrollSheetRecord row) onPickLocation;

  const PayrollSheetActions({
    required this.onLineItems,
    required this.onOutstanding,
    required this.onRecalculate,
    required this.onDelete,
    required this.onPickLocation,
  });
}

const double _kRowHeight = 38;
const double _kHeaderHeight = 32;
const double _kSerialWidth = 46;
const double _kMinZoom = 0.5;
const double _kMaxZoom = 2.5;

/// The sheet's canvas: a spreadsheet of the run's records.
///
/// * Rows and columns are built only where they are on screen, so a long run
///   with a hundred columns stays light.
/// * The row number (S/N) is frozen like an Excel row header; on a wide screen
///   the columns the user pinned are frozen after it.
/// * Two fingers zoom the sheet, the way a spreadsheet app does.
/// * Tapping an editable cell outlines it and opens it for typing; leaving it
///   saves the change.
///
/// It lives in a `NestedScrollView` body: its vertical list is the page's
/// primary scrollable, so scrolling it also collapses the app bar.
class PayrollSheetGrid extends StatefulWidget {
  final PayrollRunSheetProvider provider;
  final List<PayrollSheetColumn> columns;
  final List<PayrollSheetRecord> rows;

  /// How many of [columns], from the first, are pinned beside the S/N.
  final int pinnedCount;

  /// Room kept clear under the last row (the breakdown handle).
  final double bottomInset;
  final PayrollSheetActions actions;

  const PayrollSheetGrid({
    super.key,
    required this.provider,
    required this.columns,
    required this.rows,
    required this.pinnedCount,
    required this.bottomInset,
    required this.actions,
  });

  @override
  State<PayrollSheetGrid> createState() => PayrollSheetGridState();
}

class PayrollSheetGridState extends State<PayrollSheetGrid> {
  final ScrollController _h = ScrollController();
  final ValueNotifier<double> _zoom = ValueNotifier<double>(1);
  final Map<int, Offset> _pointers = {};
  double _pinchStartDistance = 0;
  double _pinchStartZoom = 1;
  bool _pinching = false;

  /// The zoom the sheet is at (1 = as drawn).
  double get zoom => _zoom.value;

  @override
  void dispose() {
    _h.dispose();
    _zoom.dispose();
    super.dispose();
  }

  /// Zooms by a button instead of a pinch.
  void zoomBy(double factor) {
    final next = (_zoom.value * factor).clamp(_kMinZoom, _kMaxZoom).toDouble();
    _applyZoom(next, null);
  }

  void resetZoom() => _applyZoom(1, null);

  // ── Pinch ─────────────────────────────────────────────────────────────────

  void _onDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 2) {
      final points = _pointers.values.toList();
      _pinchStartDistance = (points[0] - points[1]).distance;
      _pinchStartZoom = _zoom.value;
      setState(() => _pinching = true);
    }
  }

  void _onMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    if (!_pinching || _pointers.length < 2 || _pinchStartDistance <= 0) return;
    final points = _pointers.values.take(2).toList();
    final distance = (points[0] - points[1]).distance;
    final next = (_pinchStartZoom * distance / _pinchStartDistance)
        .clamp(_kMinZoom, _kMaxZoom)
        .toDouble();
    // A step smaller than this is not worth laying the whole sheet out again.
    if ((next - _zoom.value).abs() < 0.015) return;
    final box = context.findRenderObject() as RenderBox?;
    final focal = box?.globalToLocal((points[0] + points[1]) / 2);
    _applyZoom(next, focal);
  }

  void _onUp(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pinching && _pointers.length < 2) setState(() => _pinching = false);
  }

  /// Sets the zoom and moves the scroll so the point under [focal] stays put.
  void _applyZoom(double next, Offset? focal) {
    final previous = _zoom.value;
    if (next == previous) return;
    final ratio = next / previous;
    final vertical = PrimaryScrollController.maybeOf(context);
    final hOffset = _h.hasClients ? _h.offset : 0.0;
    final vOffset = (vertical?.hasClients ?? false) ? vertical!.offset : 0.0;
    final fx = focal?.dx ?? 0;
    final fy = focal?.dy ?? 0;
    const header = 2 * _kHeaderHeight;
    final newH = (hOffset + fx) * ratio - fx;
    final newV =
        (vOffset + fy - header * previous) * ratio - (fy - header * next);
    _zoom.value = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_h.hasClients) {
        _h.jumpTo(newH.clamp(0, _h.position.maxScrollExtent).toDouble());
      }
      if (vertical != null && vertical.hasClients) {
        vertical.jumpTo(
          newV.clamp(0, vertical.position.maxScrollExtent).toDouble(),
        );
      }
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        child: ValueListenableBuilder<double>(
          valueListenable: _zoom,
          builder: (context, zoom, _) =>
              _buildSheet(context, constraints, zoom),
        ),
      ),
    );
  }

  Widget _buildSheet(
    BuildContext context,
    BoxConstraints constraints,
    double zoom,
  ) {
    final layout = _SheetLayout(widget.columns, widget.pinnedCount, zoom);
    final width = math.max(layout.totalWidth, constraints.maxWidth);
    final physics = _pinching
        ? const NeverScrollableScrollPhysics()
        : const ClampingScrollPhysics();

    return SingleChildScrollView(
      controller: _h,
      scrollDirection: Axis.horizontal,
      physics: physics,
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            _SheetHeader(
              layout: layout,
              h: _h,
              viewport: constraints.maxWidth,
              zoom: zoom,
            ),
            Expanded(
              child: ListView.builder(
                primary: true,
                physics: physics,
                itemExtent: _kRowHeight * zoom,
                itemCount: widget.rows.length,
                padding: EdgeInsets.only(bottom: widget.bottomInset),
                itemBuilder: (context, index) => _SheetRow(
                  key: ValueKey(widget.rows[index].id),
                  layout: layout,
                  h: _h,
                  viewport: constraints.maxWidth,
                  zoom: zoom,
                  index: index,
                  row: widget.rows[index],
                  provider: widget.provider,
                  actions: widget.actions,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Layout ──────────────────────────────────────────────────────────────────

class _HeaderGroup {
  final String label;
  final int start;
  final int end;

  /// A lone column that spans both header rows.
  final bool tall;
  final bool frozen;

  const _HeaderGroup(this.label, this.start, this.end, this.tall, this.frozen);
}

/// Where every column sits at one zoom: S/N first, then the pinned columns,
/// then the rest. Scrolling columns slide under the frozen ones.
class _SheetLayout {
  final List<PayrollSheetColumn> columns;
  final int pinnedCount;
  final double zoom;
  final double serialWidth;
  late final List<double> lefts;
  late final List<double> widths;
  late final double frozenWidth;
  late final double totalWidth;
  late final List<_HeaderGroup> groups;

  _SheetLayout(this.columns, this.pinnedCount, this.zoom)
    : serialWidth = _kSerialWidth * zoom {
    final lefts = <double>[];
    final widths = <double>[];
    var x = serialWidth;
    for (final c in columns) {
      final w = c.width * zoom;
      lefts.add(x);
      widths.add(w);
      x += w;
    }
    this.lefts = lefts;
    this.widths = widths;
    totalWidth = x;
    frozenWidth = pinnedCount == 0
        ? serialWidth
        : lefts[pinnedCount - 1] + widths[pinnedCount - 1];

    final groups = <_HeaderGroup>[];
    var i = 0;
    while (i < columns.length) {
      final c = columns[i];
      final frozen = i < pinnedCount;
      if (c.tall) {
        groups.add(_HeaderGroup(c.header, i, i + 1, true, frozen));
        i++;
        continue;
      }
      var j = i + 1;
      while (j < columns.length &&
          !columns[j].tall &&
          columns[j].category == c.category &&
          (j < pinnedCount) == frozen) {
        j++;
      }
      groups.add(
        _HeaderGroup(
          payrollSheetCategoryLabels[c.category] ?? c.category,
          i,
          j,
          false,
          frozen,
        ),
      );
      i = j;
    }
    this.groups = groups;
  }

  /// The columns of [start]..[end) that are on screen.
  bool onScreen(int index, double offset, double viewport) {
    final left = lefts[index];
    return left + widths[index] > offset && left < offset + viewport;
  }
}

// ── Header ──────────────────────────────────────────────────────────────────

class _SheetHeader extends StatelessWidget {
  final _SheetLayout layout;
  final ScrollController h;
  final double viewport;
  final double zoom;

  const _SheetHeader({
    required this.layout,
    required this.h,
    required this.viewport,
    required this.zoom,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.10),
      scheme.surface,
    );
    final hh = _kHeaderHeight * zoom;
    final style = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.bold,
      fontSize: 11.5 * zoom,
    );

    Widget cell(String text, double w, double height, {double? top}) {
      return Container(
        width: w,
        height: height,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 4 * zoom),
        decoration: BoxDecoration(
          color: base,
          border: Border(
            right: BorderSide(color: theme.dividerColor),
            bottom: BorderSide(color: theme.dividerColor),
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      );
    }

    return SizedBox(
      height: 2 * hh,
      child: AnimatedBuilder(
        animation: h,
        builder: (context, _) {
          final offset = h.hasClients ? h.offset : 0.0;
          final scrolling = <Widget>[];
          final frozen = <Widget>[];

          for (final g in layout.groups) {
            final left = layout.lefts[g.start];
            final right = layout.lefts[g.end - 1] + layout.widths[g.end - 1];
            final width = right - left;
            if (!g.frozen && (right <= offset || left >= offset + viewport)) {
              continue;
            }
            final target = g.frozen ? frozen : scrolling;
            final shift = g.frozen ? offset : 0.0;
            if (g.tall) {
              target.add(
                Positioned(
                  left: left + shift,
                  top: 0,
                  child: cell(g.label, width, 2 * hh),
                ),
              );
              continue;
            }
            target.add(
              Positioned(
                left: left + shift,
                top: 0,
                child: cell(g.label, width, hh),
              ),
            );
            for (var i = g.start; i < g.end; i++) {
              if (!g.frozen && !layout.onScreen(i, offset, viewport)) continue;
              target.add(
                Positioned(
                  left: layout.lefts[i] + shift,
                  top: hh,
                  child: cell(layout.columns[i].header, layout.widths[i], hh),
                ),
              );
            }
          }

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              ...scrolling,
              ...frozen,
              Positioned(
                left: offset,
                top: 0,
                child: cell('#', layout.serialWidth, 2 * hh),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Row ─────────────────────────────────────────────────────────────────────

final RegExp _moneyLike = RegExp(r'^[\d,]+\.\d\d$');

class _SheetRow extends StatefulWidget {
  final _SheetLayout layout;
  final ScrollController h;
  final double viewport;
  final double zoom;
  final int index;
  final PayrollSheetRecord row;
  final PayrollRunSheetProvider provider;
  final PayrollSheetActions actions;

  const _SheetRow({
    super.key,
    required this.layout,
    required this.h,
    required this.viewport,
    required this.zoom,
    required this.index,
    required this.row,
    required this.provider,
    required this.actions,
  });

  @override
  State<_SheetRow> createState() => _SheetRowState();
}

class _SheetRowState extends State<_SheetRow> {
  /// The positioned cells built so far, by column. Scrolling sideways only
  /// moves cells in and out of view, so a cell that stays in view is reused
  /// as it is (same widget, nothing to rebuild) and only the frozen ones are
  /// re-positioned. Cleared whenever the row itself is rebuilt: a new zoom, a
  /// changed record, a selection, a ticked checkbox.
  final Map<int, Widget> _cache = {};

  _SheetLayout get layout => widget.layout;
  ScrollController get h => widget.h;
  double get viewport => widget.viewport;
  double get zoom => widget.zoom;
  int get index => widget.index;
  PayrollSheetRecord get row => widget.row;
  PayrollRunSheetProvider get provider => widget.provider;
  PayrollSheetActions get actions => widget.actions;

  /// Slightly tinted when the row is ticked for disbursement, so it reads
  /// through the sheet without hiding the figures.
  Color _background(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var color = scheme.surface;
    if (index.isOdd) {
      color = Color.alphaBlend(
        scheme.onSurface.withValues(alpha: 0.035),
        color,
      );
    }
    if (row.isPaid) {
      color = Color.alphaBlend(Colors.green.withValues(alpha: 0.07), color);
    }
    if (provider.isMarkedForDisbursement(row)) {
      color = Color.alphaBlend(scheme.primary.withValues(alpha: 0.16), color);
    }
    return color;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = _background(context);
    final rowHeight = _kRowHeight * zoom;
    final border = BorderSide(color: theme.dividerColor.withValues(alpha: 0.6));
    _cache.clear();

    Widget frame(Widget child, double width, {bool selected = false}) {
      return Container(
        width: width,
        height: rowHeight,
        padding: EdgeInsets.symmetric(horizontal: 6 * zoom),
        decoration: BoxDecoration(
          color: background,
          border: Border(right: border, bottom: border),
        ),
        foregroundDecoration: selected
            ? BoxDecoration(
                border: Border.all(color: AppTheme.primaryColor, width: 2),
              )
            : null,
        alignment: Alignment.center,
        child: child,
      );
    }

    return AnimatedBuilder(
      animation: h,
      builder: (context, _) {
        final offset = h.hasClients ? h.offset : 0.0;
        final scrolling = <Widget>[];
        final frozen = <Widget>[];

        for (var i = 0; i < layout.columns.length; i++) {
          final isFrozen = i < layout.pinnedCount;
          if (!isFrozen && !layout.onScreen(i, offset, viewport)) continue;
          final column = layout.columns[i];
          // The framed cell is built once; only a frozen one is moved.
          final cell = _cache.putIfAbsent(i, () {
            final selected = provider.isSelected(row.id, column.key);
            return frame(
              _SheetCell(
                row: row,
                column: column,
                provider: provider,
                actions: actions,
                zoom: zoom,
                selected: selected,
              ),
              layout.widths[i],
              selected: selected,
            );
          });
          (isFrozen ? frozen : scrolling).add(
            Positioned(
              key: ValueKey(i),
              left: layout.lefts[i] + (isFrozen ? offset : 0),
              top: 0,
              child: cell,
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            ...scrolling,
            ...frozen,
            Positioned(
              left: offset,
              top: 0,
              child: frame(
                provider.isSaving(row.id)
                    ? SizedBox(
                        width: 12 * zoom,
                        height: 12 * zoom,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        '${index + 1}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 11.5 * zoom,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                layout.serialWidth,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Cell ────────────────────────────────────────────────────────────────────

class _SheetCell extends StatelessWidget {
  final PayrollSheetRecord row;
  final PayrollSheetColumn column;
  final PayrollRunSheetProvider provider;
  final PayrollSheetActions actions;
  final double zoom;
  final bool selected;

  const _SheetCell({
    required this.row,
    required this.column,
    required this.provider,
    required this.actions,
    required this.zoom,
    required this.selected,
  });

  Widget _text(
    BuildContext context,
    String text, {
    bool? bold,
    Color? color,
    bool? start,
  }) {
    final theme = Theme.of(context);
    final money = _moneyLike.hasMatch(text);
    return Align(
      alignment: (start ?? column.alignStart)
          ? Alignment.centerLeft
          : (money ? Alignment.centerRight : Alignment.center),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12 * zoom,
          fontWeight: (bold ?? column.bold) ? FontWeight.bold : null,
          color: color,
        ),
      ),
    );
  }

  /// A small icon button that is exactly its drawn size. (An [IconButton]
  /// pads itself out to a 48px tap target whatever the zoom, which pushed the
  /// pair apart and past the cell when zoomed out; it is also a heavy widget
  /// to build for every row.)
  Widget _actionIcon(
    BuildContext context, {
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final tint = onTap == null
        ? theme.disabledColor
        : (color ?? theme.colorScheme.onSurfaceVariant);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: 15 * zoom,
        child: SizedBox(
          width: 28 * zoom,
          height: 28 * zoom,
          child: Icon(icon, size: 17 * zoom, color: tint),
        ),
      ),
    );
  }

  Widget _button(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6 * zoom, vertical: 3 * zoom),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3 * zoom,
          children: [
            Icon(icon, size: 13 * zoom, color: AppTheme.primaryColor),
            Text(
              label,
              style: TextStyle(
                fontSize: 11 * zoom,
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    switch (column.kind) {
      case PayrollColumnKind.value:
        final isDays = column.key == 'total_days_in_the_month';
        final mismatch = isDays && row.hasDayMismatch;
        return _text(
          context,
          column.text?.call(row) ?? '',
          color: mismatch ? AppTheme.dangerColor : null,
          bold: mismatch ? true : null,
        );

      case PayrollColumnKind.input:
        final editable = provider.canEdit(row, column);
        if (!editable) {
          return _text(
            context,
            column.isInput
                ? column.textOf(row)
                : (column.text?.call(row) ?? ''),
            color: theme.colorScheme.onSurfaceVariant,
          );
        }
        if (selected) {
          return _CellEditor(
            key: ValueKey('${row.id}/${column.key}'),
            initial: column.editTextOf(row),
            isText: column.isText,
            isDay: column.isDay,
            zoom: zoom,
            alignStart: column.alignStart,
            onCommit: (text) {
              provider.commit(recordId: row.id, column: column, text: text);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (provider.isSelected(row.id, column.key)) {
                  provider.clearSelection();
                }
              });
            },
          );
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => provider.selectCell(row.id, column.key),
          child: Container(
            color: AppTheme.primaryColor.withValues(alpha: 0.05),
            child: _text(context, column.textOf(row)),
          ),
        );

      case PayrollColumnKind.location:
        final text = column.text?.call(row) ?? '';
        if (provider.isReadOnly || row.isPaid) return _text(context, text);
        return InkWell(
          onTap: () => actions.onPickLocation(row),
          child: Row(
            children: [
              Expanded(child: _text(context, text, start: true)),
              Icon(Icons.arrow_drop_down_rounded, size: 18 * zoom),
            ],
          ),
        );

      case PayrollColumnKind.outstanding:
        final items = row.json['outstanding_items'];
        final list = items is List ? items : const [];
        final total = list.fold<double>(
          0,
          (s, e) =>
              s +
              (e is Map
                  ? (double.tryParse('${e['total_outstanding']}') ?? 0)
                  : 0),
        );
        if (total <= 0) return _text(context, '—');
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4 * zoom,
          children: [
            Text(
              payrollCellMoney(total),
              style: TextStyle(
                fontSize: 11 * zoom,
                fontWeight: FontWeight.w600,
                color: AppTheme.dangerColor,
              ),
            ),
            _button(
              context,
              '${list.length} item${list.length == 1 ? '' : 's'}',
              Icons.assignment_late_outlined,
              () => actions.onOutstanding(row),
            ),
          ],
        );

      case PayrollColumnKind.lineItems:
        return Center(
          child: _button(
            context,
            'View',
            Icons.visibility_outlined,
            () => actions.onLineItems(row),
          ),
        );

      case PayrollColumnKind.disbursed:
        if (row.isPaid) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 16 * zoom,
                color: Colors.green,
              ),
              Text(
                'PAID',
                style: TextStyle(
                  fontSize: 8 * zoom,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          );
        }
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 22 * zoom,
                height: 22 * zoom,
                child: Checkbox(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  value: provider.isMarkedForDisbursement(row),
                  onChanged: (_) => provider.toggleDisbursement(row),
                ),
              ),
              if (row.amountPaid > 0)
                Text(
                  'PART',
                  style: TextStyle(
                    fontSize: 8 * zoom,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade800,
                  ),
                ),
            ],
          ),
        );

      case PayrollColumnKind.actions:
        final busy = provider.isBusy;
        return Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _actionIcon(
                context,
                key: ValueKey('recalculate-${row.id}'),
                label: 'Recalculate record',
                icon: Icons.restart_alt_rounded,
                onTap: busy ? null : () => actions.onRecalculate(row),
              ),
              _actionIcon(
                context,
                key: ValueKey('delete-${row.id}'),
                label: 'Delete record',
                icon: Icons.delete_outline_rounded,
                color: AppTheme.dangerColor,
                onTap: busy ? null : () => actions.onDelete(row),
              ),
            ],
          ),
        );
    }
  }
}

// ── Editor ──────────────────────────────────────────────────────────────────

/// A cell open for typing. It saves once, when focus leaves it (another tap,
/// the keyboard's Done, scrolling).
class _CellEditor extends StatefulWidget {
  final String initial;
  final bool isText;
  final bool isDay;
  final double zoom;
  final bool alignStart;
  final ValueChanged<String> onCommit;

  const _CellEditor({
    super.key,
    required this.initial,
    required this.isText,
    required this.isDay,
    required this.zoom,
    required this.alignStart,
    required this.onCommit,
  });

  @override
  State<_CellEditor> createState() => _CellEditorState();
}

class _CellEditorState extends State<_CellEditor> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );
  final FocusNode _focus = FocusNode();
  bool _hadFocus = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _hadFocus = true;
    } else if (_hadFocus) {
      _finish();
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onCommit(_controller.text);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: _controller,
      focusNode: _focus,
      maxLines: 1,
      textAlign: widget.alignStart ? TextAlign.start : TextAlign.right,
      keyboardType: widget.isText
          ? TextInputType.text
          : TextInputType.numberWithOptions(decimal: !widget.isDay),
      inputFormatters: widget.isText
          ? null
          : [
              FilteringTextInputFormatter.allow(
                widget.isDay ? RegExp(r'[0-9]') : RegExp(r'[0-9.,]'),
              ),
            ],
      textInputAction: TextInputAction.done,
      style: theme.textTheme.bodySmall?.copyWith(fontSize: 12 * widget.zoom),
      cursorHeight: 14 * widget.zoom,
      decoration: const InputDecoration(
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        contentPadding: EdgeInsets.zero,
      ),
      onSubmitted: (_) => _focus.unfocus(),
      onTapOutside: (_) => _focus.unfocus(),
    );
  }
}
