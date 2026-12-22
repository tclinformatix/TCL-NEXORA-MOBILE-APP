import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nexora/utils/color_utils.dart';

import '../../theme/app_theme.dart';
import '../forms/custom_text_form_field.dart';

/// A global, searchable, paginated **multi**-select dropdown that keeps the
/// look and feel of [SearchableDropdown] (a form-field-styled closed state
/// that opens an anchored panel) rather than routing to a separate modal
/// like [MultiSelectPickerSheet].
///
/// Behaviour:
/// - The closed field shows the selection as removable chips; that chip area
///   is height-capped ([chipsAreaMaxHeight]) and scrolls once it overflows.
/// - Selected items are **removed** from the option list in the open panel
///   (they're already visible as chips), so option rows carry no checkbox —
///   tapping a row just adds it.
/// - `SELECT ALL` / `DESELECT ALL` show contextually: only `SELECT ALL` when
///   nothing loaded is selected, only `DESELECT ALL` when everything loaded
///   is selected, both when the loaded page is partially selected. They act
///   on the currently-loaded options only.
/// - When every loaded option is selected the panel shows an empty state;
///   the "Load More Options" footer stays visible while [hasMore] is true.
///
/// State is **controlled**: the caller owns [selectedItems] (the full
/// selected objects, so chips still resolve after a search replaces
/// [options]) and gets the next full selection back through [onChanged].
///
/// Pagination: pass [hasMore] / [onLoadMore] to show the "Load More Options"
/// footer. Like [SearchableDropdown], this panel is a plain, live-rebuilding
/// overlay rather than a routed/snapshotted menu, so appended pages show up
/// live while it stays open.
class MultiSelectSearchableDropdown<T> extends StatefulWidget {
  final String label;
  final IconData? icon;
  final bool isRequired;
  final bool isDense;
  final bool enabled;

  /// Placeholder shown in the closed field when nothing is selected.
  final String hint;

  /// Placeholder for the search box inside the open panel.
  final String searchHint;

  /// Currently loaded / filtered options.
  final List<T> options;

  /// The full selected objects (source of truth for the chips).
  final List<T> selectedItems;

  final Object Function(T item) idOf;
  final String Function(T item) chipLabel;
  final Widget Function(BuildContext context, T item, bool selected)
  optionBuilder;

  /// Called with the next full selection whenever it changes.
  final ValueChanged<List<T>> onChanged;

  final ValueChanged<String>? onSearchChanged;
  final TextEditingController? searchController;

  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  /// Whether to render the "Selected: N" badge on the label row.
  final bool showSelectedCount;

  /// Whether to render a separator between options.
  final bool showItemSeparator;

  /// Max height of the selected-chips area in the closed field before it
  /// starts scrolling.
  final double chipsAreaMaxHeight;

  final String? disabledHint;

  const MultiSelectSearchableDropdown({
    super.key,
    required this.label,
    this.icon,
    this.isRequired = false,
    this.isDense = false,
    this.enabled = true,
    this.hint = 'Select…',
    this.searchHint = 'Search…',
    required this.options,
    required this.selectedItems,
    required this.idOf,
    required this.chipLabel,
    required this.optionBuilder,
    required this.onChanged,
    this.onSearchChanged,
    this.searchController,
    this.isLoading = false,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.showSelectedCount = true,
    this.showItemSeparator = false,
    this.chipsAreaMaxHeight = 140,
    this.disabledHint,
  });

  @override
  State<MultiSelectSearchableDropdown<T>> createState() =>
      _MultiSelectSearchableDropdownState<T>();
}

/// The device's raw top/bottom safe-area insets (status bar / notch, and
/// gesture bar / home indicator), read directly from the platform [View]
/// rather than the ambient [MediaQuery].
///
/// An ancestor [SafeArea] — such as the one
/// `showModalBottomSheet(useSafeArea: true)` wraps its content in — marks
/// its consumed padding as spent for regular child content via
/// `MediaQuery.removePadding`. But the panel paints into the [Overlay]'s own
/// coordinate space, outside that [Padding] box, so relying on the (already
/// zeroed-out) ambient `MediaQuery.padding` there would under-count the real
/// inset and let the panel render under the gesture bar. Going straight to
/// the [View] sidesteps that bookkeeping entirely.
EdgeInsets _rawSafeInsets(BuildContext context) {
  final view = View.of(context);
  final ratio = view.devicePixelRatio;
  final bottom = math.max(
    view.padding.bottom / ratio,
    view.viewInsets.bottom / ratio,
  );
  return EdgeInsets.only(top: view.padding.top / ratio, bottom: bottom);
}

class _MultiSelectSearchableDropdownState<T>
    extends State<MultiSelectSearchableDropdown<T>>
    with WidgetsBindingObserver {
  final _portalController = OverlayPortalController();
  final _link = LayerLink();
  final _fieldKey = GlobalKey();
  final _chipsScrollController = ScrollController();
  TextEditingController? _internalSearchController;

  bool _open = false;
  bool _openUpward = false;
  double _panelWidth = 280;

  TextEditingController get _searchController =>
      widget.searchController ??
      (_internalSearchController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _internalSearchController?.dispose();
    _chipsScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    // Relying solely on `MediaQuery.of(context)` inside `_panelMaxHeightFor`
    // to trigger a rebuild only worked for the *first* keyboard show/hide
    // while a menu stayed open — not reliably on every subsequent toggle,
    // given how `OverlayPortal`'s deferred-layout overlay child interacts
    // with `InheritedWidget` dependency tracking. `didChangeMetrics` is the
    // framework's direct, unconditional "window metrics changed" signal
    // (dropdown_button2 leaned on the same hook for this exact reason), so
    // force a rebuild here instead whenever the menu is open.
    if (_open) setState(() {});
  }

  void _addItem(T item) {
    final id = widget.idOf(item);
    if (widget.selectedItems.any((e) => widget.idOf(e) == id)) return;
    widget.onChanged([...widget.selectedItems, item]);
  }

  void _removeItem(T item) {
    final id = widget.idOf(item);
    widget.onChanged(
      widget.selectedItems
          .where((e) => widget.idOf(e) != id)
          .toList(growable: false),
    );
  }

  /// Adds every currently-loaded option to the selection.
  void _selectAllLoaded() {
    final selectedIds = widget.selectedItems.map(widget.idOf).toSet();
    final next = [...widget.selectedItems];
    for (final item in widget.options) {
      if (selectedIds.add(widget.idOf(item))) next.add(item);
    }
    widget.onChanged(next);
  }

  /// Removes every currently-loaded option from the selection (selections
  /// made against other pages / searches are left alone).
  void _deselectAllLoaded() {
    final loadedIds = widget.options.map(widget.idOf).toSet();
    widget.onChanged(
      widget.selectedItems
          .where((e) => !loadedIds.contains(widget.idOf(e)))
          .toList(growable: false),
    );
  }

  void _toggleOverlay() {
    if (_open) {
      _close();
    } else {
      _openOverlay();
    }
  }

  void _openOverlay() {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final size = box.size;
    final topLeft = box.localToGlobal(Offset.zero);
    final mediaQuery = MediaQuery.of(context);
    final safeInsets = _rawSafeInsets(context);
    final screenHeight = mediaQuery.size.height - safeInsets.bottom;
    final spaceBelow = screenHeight - (topLeft.dy + size.height);
    final spaceAbove = topLeft.dy - safeInsets.top;

    setState(() {
      _panelWidth = size.width;
      _openUpward = spaceBelow < 300 && spaceAbove > spaceBelow;
      _open = true;
    });
    _portalController.show();
  }

  /// Space available for the panel in the already-chosen direction
  /// (`_openUpward`), recomputed on *every* overlay build rather than only
  /// once when the menu opened. The global keyboard-avoidance wrapper (see
  /// `main.dart`) can push the whole app — this field included — up by a
  /// large amount well after the menu is already open, which would
  /// otherwise leave a stale, oversized panel rendering past the status
  /// bar. Reading `MediaQuery` here (via the overlay's own `context`, not
  /// just the tap handler's) is what makes this reactive: it registers this
  /// computation as a dependent of `MediaQuery`, so it re-runs whenever the
  /// keyboard shows or hides.
  double _panelMaxHeightFor(BuildContext context) {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return 300.0;
    final size = box.size;
    final topLeft = box.localToGlobal(Offset.zero);
    final mediaQuery = MediaQuery.of(context);
    final safeInsets = _rawSafeInsets(context);
    final screenHeight = mediaQuery.size.height - safeInsets.bottom;
    final spaceBelow = screenHeight - (topLeft.dy + size.height);
    final spaceAbove = topLeft.dy - safeInsets.top;
    return ((_openUpward ? spaceAbove : spaceBelow) - 6.0).clamp(160.0, 420.0);
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _portalController.hide();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: _buildOverlay,
      child: CompositedTransformTarget(
        link: _link,
        child: _buildField(context),
      ),
    );
  }

  // ── Closed field ────────────────────────────────────────────────────────

  Widget _buildField(BuildContext context) {
    final theme = Theme.of(context);
    final selected = widget.selectedItems;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: RichText(
                text: TextSpan(
                  text: widget.label,
                  style: theme.textTheme.labelLarge,
                  children: [
                    TextSpan(
                      text: widget.isRequired ? ' *' : '',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.showSelectedCount) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(
                  color: AppTheme.primaryColor.withAlpha(30),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Text(
                  'Selected: ${selected.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: _fieldKey,
          onTap: widget.enabled ? _toggleOverlay : null,
          child: InputDecorator(
            isEmpty: selected.isEmpty,
            decoration: InputDecoration(
              enabled: widget.enabled,
              isDense: widget.isDense,
              contentPadding: EdgeInsets.symmetric(
                horizontal: widget.isDense ? 8 : 12,
                vertical: selected.isEmpty ? (widget.isDense ? 10 : 14) : 8,
              ),
              prefixIcon: widget.icon != null ? Icon(widget.icon) : null,
              suffixIcon: AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: const Duration(milliseconds: 150),
                child: const Icon(Icons.keyboard_arrow_down_rounded),
              ),
              border: _open
                  ? const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                      borderSide: BorderSide(
                        color: AppTheme.formFieldBorderColorActive,
                      ),
                    )
                  : null,
            ),
            child: selected.isEmpty
                ? Text(
                    widget.hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.hintColor,
                    ),
                  )
                : ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: widget.chipsAreaMaxHeight,
                    ),
                    child: Scrollbar(
                      controller: _chipsScrollController,
                      child: SingleChildScrollView(
                        controller: _chipsScrollController,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: selected
                                .map(
                                  (item) => _SelectedChip(
                                    label: widget.chipLabel(item),
                                    onRemove: widget.enabled
                                        ? () => _removeItem(item)
                                        : null,
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (!widget.enabled && widget.disabledHint != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(widget.disabledHint!, style: theme.textTheme.bodySmall),
          ),
        ],
      ],
    );
  }

  // ── Open panel ──────────────────────────────────────────────────────────

  Widget _buildOverlay(BuildContext context) {
    final selectedIds = widget.selectedItems.map(widget.idOf).toSet();
    final visibleOptions = widget.options
        .where((o) => !selectedIds.contains(widget.idOf(o)))
        .toList(growable: false);

    final loadedCount = widget.options.length;
    final loadedSelectedCount = loadedCount - visibleOptions.length;
    final showSelectAll = loadedCount > 0 && loadedSelectedCount < loadedCount;
    final showDeselectAll = loadedSelectedCount > 0;

    final String emptyMessage;
    if (loadedCount == 0) {
      emptyMessage = 'No options found';
    } else if (widget.hasMore) {
      emptyMessage = 'All loaded options selected — load more below';
    } else {
      emptyMessage = 'All options selected';
    }

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _close,
          ),
        ),
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: _openUpward ? Alignment.topLeft : Alignment.bottomLeft,
          followerAnchor: _openUpward
              ? Alignment.bottomLeft
              : Alignment.topLeft,
          offset: Offset(0, _openUpward ? -6 : 6),
          child: Align(
            alignment: _openUpward ? Alignment.bottomLeft : Alignment.topLeft,
            child: SizedBox(
              width: _panelWidth,
              child: _MultiSelectPanel(
                maxHeight: _panelMaxHeightFor(context),
                searchController: _searchController,
                searchHint: widget.searchHint,
                onSearchChanged: widget.onSearchChanged,
                visibleCount: visibleOptions.length,
                onSelectAll: showSelectAll ? _selectAllLoaded : null,
                onDeselectAll: showDeselectAll ? _deselectAllLoaded : null,
                showItemSeparator: widget.showItemSeparator,
                isLoading: widget.isLoading,
                hasMore: widget.hasMore,
                isLoadingMore: widget.isLoadingMore,
                onLoadMore: widget.onLoadMore,
                emptyMessage: emptyMessage,
                optionCount: visibleOptions.length,
                optionTileBuilder: (context, index) {
                  final item = visibleOptions[index];
                  return MultiSelectOptionTile(
                    selected: false,
                    showCheckbox: false,
                    onToggle: () => _addItem(item),
                    child: widget.optionBuilder(context, item, false),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectedChip extends StatelessWidget {
  final String label;
  final VoidCallback? onRemove;

  const _SelectedChip({required this.label, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final accentColor = Theme.of(context).brightness == Brightness.dark
        ? AppTheme.primaryColor.toMaterialColor.shade600
        : AppTheme.primaryColor.toMaterialColor;
    return Container(
      padding: const EdgeInsets.only(left: 8, right: 4, top: 2, bottom: 2),
      decoration: ShapeDecoration(
        color: accentColor.withAlpha(28),
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: accentColor.withAlpha(90)),
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 2),
            Semantics(
              button: true,
              label: 'Remove $label',
              excludeSemantics: true,
              child: InkWell(
                onTap: onRemove,
                customBorder: const CircleBorder(),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MultiSelectPanel extends StatefulWidget {
  final double maxHeight;
  final TextEditingController searchController;
  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final int visibleCount;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDeselectAll;
  final bool showItemSeparator;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final String emptyMessage;
  final int optionCount;
  final Widget Function(BuildContext, int) optionTileBuilder;

  const _MultiSelectPanel({
    required this.maxHeight,
    required this.searchController,
    required this.searchHint,
    required this.onSearchChanged,
    required this.visibleCount,
    required this.onSelectAll,
    required this.onDeselectAll,
    this.showItemSeparator = false,
    required this.isLoading,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onLoadMore,
    required this.emptyMessage,
    required this.optionCount,
    required this.optionTileBuilder,
  });

  @override
  State<_MultiSelectPanel> createState() => _MultiSelectPanelState();
}

class _MultiSelectPanelState extends State<_MultiSelectPanel> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final searchController = widget.searchController;
    final visibleCount = widget.visibleCount;
    final showSelectAll = widget.onSelectAll != null;
    final showDeselectAll = widget.onDeselectAll != null;

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: ListenableBuilder(
                listenable: searchController,
                builder: (context, _) => CustomTextFormField(
                  controller: searchController,
                  hint: widget.searchHint,
                  isDense: true,
                  autoFocus: false,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  onChanged: (v) => widget.onSearchChanged?.call(v ?? ''),
                  suffix: searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          onPressed: () {
                            searchController.clear();
                            widget.onSearchChanged?.call('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                  maxLines: 1,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Showing $visibleCount option${visibleCount == 1 ? '' : 's'}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (showSelectAll)
                    TextButton(
                      onPressed: widget.onSelectAll,
                      child: const Text('Select All'),
                    ),
                  if (showSelectAll && showDeselectAll)
                    Text('|', style: theme.textTheme.labelLarge),
                  if (showDeselectAll)
                    TextButton(
                      onPressed: widget.onDeselectAll,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.dangerColor,
                      ),
                      child: const Text('Deselect All'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(child: _optionsArea(context)),
            if (widget.hasMore) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextButton.icon(
                  onPressed: widget.isLoadingMore ? null : widget.onLoadMore,
                  icon: widget.isLoadingMore
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more_rounded, size: 18),
                  label: Text(
                    widget.isLoadingMore ? 'Loading…' : 'Load More Options',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _optionsArea(BuildContext context) {
    if (widget.isLoading && widget.optionCount == 0) {
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (widget.optionCount == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Center(
          child: Text(
            widget.emptyMessage,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _scrollController,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: widget.optionCount,
        itemBuilder: widget.optionTileBuilder,
        separatorBuilder: (context, index) {
          if (widget.showItemSeparator) {
            return Divider(
              color: Theme.of(context).dividerColor.withAlpha(60),
              height: 4,
            );
          }
          else {
            return const SizedBox.shrink();
          }
        },
      ),
    );
  }
}

/// Wrapper for a single option row in a multi-select list: renders [child]
/// (the caller's custom design), optionally with a leading checkbox and a
/// selected-row tint, and forwards taps anywhere on the row to [onToggle].
///
/// Standalone-reusable — [MultiSelectSearchableDropdown] uses it internally
/// (with `showCheckbox: false`, since selected rows are hidden there), but
/// any custom multi-select list can too.
class MultiSelectOptionTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onToggle;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showCheckbox;

  const MultiSelectOptionTile({
    super.key,
    required this.selected,
    required this.onToggle,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    this.showCheckbox = true,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.primaryColor.withAlpha(22)
          : Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showCheckbox) ...[
                IgnorePointer(
                  child: Checkbox(
                    value: selected,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (_) {},
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
