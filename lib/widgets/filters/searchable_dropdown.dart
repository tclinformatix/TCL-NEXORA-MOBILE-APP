import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

import '../../theme/app_theme.dart';

/// Searchable, optionally-paginated single-select dropdown used throughout
/// the app for filter drawers and forms.
///
/// Pagination:
/// pass [hasMore] and [onLoadMore] to append a "Load More" row at the end of
/// the open panel. Tapping it only calls [onLoadMore] — unlike every other
/// row, it never touches the field's value — so the panel is a plain,
/// live-rebuilding overlay (`OverlayPortal` + `CompositedTransformFollower`,
/// the same approach `MultiSelectSearchableDropdown` uses) rather than a
/// routed menu: it stays open and keeps its scroll position while the caller
/// appends to [values], instead of closing on every tap the way a routed
/// dropdown menu (e.g. the `dropdown_button2` package this used to be built
/// on) always does.
///
/// Fetch on open:
/// pass [onOpen] to load [values] lazily — it fires each time the menu opens,
/// and the open panel shows its loading state while [isLoading] is true. Pair
/// it with [filterLocally] and a [searchController] when the source isn't
/// searchable or paginated.
class SearchableDropdown extends FormField<String> {
  final String label;
  final IconData? icon;
  final double width;
  final String defaultValue;
  final String? selectedValue;
  final TextEditingController? searchController;
  final String? searchHint;
  final String? disabledHint;
  final bool isLoading;
  final bool isDense;
  final bool? isRequired;
  final List<String>? values;
  final void Function(String?) onChanged;
  final String? errorText;
  final AutovalidateMode? autoValidateMode;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final String loadMoreLabel;
  final bool filterLocally;
  final VoidCallback? onOpen;

  SearchableDropdown({
    super.key,
    required this.label,
    this.icon,
    this.width = double.infinity,
    required this.defaultValue,
    this.selectedValue,
    this.searchController,
    this.searchHint,
    bool enabled = true,
    this.disabledHint,
    this.isLoading = false,
    this.isDense = false,
    this.isRequired = false,
    this.values,
    required this.onChanged,
    String? Function(String?)? validator,
    this.errorText,
    this.autoValidateMode,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.loadMoreLabel = 'Load More',
    this.filterLocally = false,
    this.onOpen,
  }) : super(
         initialValue: selectedValue ?? defaultValue,
         enabled: enabled,
         // An explicit `errorText` overrides/disables the validator entirely
         // (kept from the previous implementation's behavior).
         validator: errorText != null ? null : validator,
         autovalidateMode: autoValidateMode,
         builder: (field) {
           return _SearchableDropdownField(
             width: width,
             label: label,
             icon: icon,
             defaultValue: defaultValue,
             searchController: searchController,
             searchHint: searchHint,
             enabled: enabled,
             disabledHint: disabledHint,
             isLoading: isLoading,
             isDense: isDense,
             isRequired: isRequired ?? false,
             values: values,
             value: field.value,
             errorText: errorText ?? field.errorText,
             hasMore: hasMore,
             isLoadingMore: isLoadingMore,
             onLoadMore: onLoadMore,
             loadMoreLabel: loadMoreLabel,
             filterLocally: filterLocally,
             onOpen: onOpen,
             onSelected: (v) {
               field.didChange(v);
               onChanged(v);
             },
           );
         },
       );

  @override
  FormFieldState<String> createState() => _SearchableDropdownFormFieldState();
}

/// Resyncs the field's value when the caller's `selectedValue` changes
/// externally (e.g. a provider auto-selecting the first company on load,
/// rather than the user picking one through this widget) — Flutter's base
/// [FormFieldState] does not do this on its own; it only seeds `_value` once
/// from `initialValue` at creation.
class _SearchableDropdownFormFieldState extends FormFieldState<String> {
  @override
  void didUpdateWidget(covariant FormField<String> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}

// ── Field + overlay ──────────────────────────────────────────────────────

/// The device's raw top/bottom safe-area insets (status bar / notch, and
/// gesture bar / home indicator), read directly from the platform [View]
/// rather than the ambient [MediaQuery].
///
/// An ancestor [SafeArea] — such as the one
/// `showModalBottomSheet(useSafeArea: true)` wraps its content in — marks
/// its consumed padding as spent for regular child content via
/// `MediaQuery.removePadding`. But the dropdown's panel paints into the
/// [Overlay]'s own coordinate space, outside that [Padding] box, so relying
/// on the (already zeroed-out) ambient `MediaQuery.padding` there would
/// under-count the real inset and let the panel render under the gesture
/// bar. Going straight to the [View] sidesteps that bookkeeping entirely.
EdgeInsets _rawSafeInsets(BuildContext context) {
  final view = View.of(context);
  final ratio = view.devicePixelRatio;
  final bottom = math.max(
    view.padding.bottom / ratio,
    view.viewInsets.bottom / ratio,
  );
  return EdgeInsets.only(top: view.padding.top / ratio, bottom: bottom);
}

class _SearchableDropdownField extends StatefulWidget {
  final double width;
  final String label;
  final IconData? icon;
  final String defaultValue;
  final TextEditingController? searchController;
  final String? searchHint;
  final bool enabled;
  final String? disabledHint;
  final bool isLoading;
  final bool isDense;
  final bool isRequired;
  final List<String>? values;
  final String? value;
  final String? errorText;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final String loadMoreLabel;
  final bool filterLocally;
  final VoidCallback? onOpen;
  final ValueChanged<String?> onSelected;

  const _SearchableDropdownField({
    required this.width,
    required this.label,
    this.icon,
    required this.defaultValue,
    this.searchController,
    this.searchHint,
    required this.enabled,
    this.disabledHint,
    required this.isLoading,
    required this.isDense,
    required this.isRequired,
    this.values,
    required this.value,
    this.errorText,
    required this.hasMore,
    required this.isLoadingMore,
    this.onLoadMore,
    required this.loadMoreLabel,
    required this.filterLocally,
    this.onOpen,
    required this.onSelected,
  });

  @override
  State<_SearchableDropdownField> createState() =>
      _SearchableDropdownFieldState();
}

class _SearchableDropdownFieldState extends State<_SearchableDropdownField>
    with WidgetsBindingObserver {
  final OverlayPortalController _portalController = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final GlobalKey _fieldKey = GlobalKey();

  bool _open = false;
  bool _openUpward = false;
  double _panelWidth = 280;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

  void _toggle() {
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
    widget.onOpen?.call();
  }

  /// Space available for the panel in the already-chosen direction
  /// (`_openUpward`), recomputed on *every* overlay build rather than only
  /// once when the menu opened. The global keyboard-avoidance wrapper (see
  /// `main.dart`) can push the whole app — this field included — up by a
  /// large amount well after the menu is already open (the search box isn't
  /// focused until the user taps it), which would otherwise leave a stale,
  /// oversized panel rendering past the status bar. Reading `MediaQuery`
  /// here (via the overlay's own `context`, not just the tap handler's) is
  /// what makes this reactive: it registers this computation as a dependent
  /// of `MediaQuery`, so it re-runs whenever the keyboard shows or hides.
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
    return ((_openUpward ? spaceAbove : spaceBelow) - 6.0).clamp(120.0, 300.0);
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _portalController.hide();
    // A local-only query has no meaning once the menu is gone, so don't let
    // it filter the list the next time the menu opens.
    if (widget.filterLocally) widget.searchController?.clear();
  }

  void _select(String? value) {
    _close();
    widget.onSelected(value);
  }

  @override
  void didUpdateWidget(covariant _SearchableDropdownField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the field becomes disabled while its menu is open, close it
    // explicitly — a disabled field shouldn't have an open menu. (`isLoading`
    // deliberately does *not* trigger this: forcing the menu shut the moment
    // a refresh starts — which can happen right as it's opened, e.g. a host
    // modal kicking off its initial async load — is jarring on its own. The
    // open panel instead shows its own loading state; see
    // `_SearchableDropdownPanel`.)
    //
    // `OverlayPortalController.hide()` asserts it's never called while
    // `SchedulerPhase.persistentCallbacks` is active — and `didUpdateWidget`
    // runs as part of that same build/update pass — so the actual close has
    // to happen right after this frame, not synchronously here.
    if (_open && !widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _close();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedValue = widget.value;
    final showClear =
        !widget.isLoading &&
        widget.enabled &&
        selectedValue != null &&
        selectedValue != widget.defaultValue;

    return SizedBox(
      width: widget.width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    text: widget.label,
                    style: Theme.of(context).textTheme.labelLarge,
                    children: [
                      TextSpan(
                        text: widget.isRequired ? ' *' : '',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppTheme.dangerColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showClear) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => widget.onSelected(null),
                  child: const Text('Clear'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          // `OverlayPortal` stays mounted unconditionally — swapping it out
          // of the tree (e.g. via `if (isLoading)`) would tear down its
          // internal showing-state out from under `_open` whenever `isLoading`
          // flips while the menu happens to be open. Only the content it
          // anchors switches between the skeleton and the real closed field —
          // and only while the menu is closed: once the user has opened it,
          // keep showing the real (interactive) field underneath rather than
          // swapping to a skeleton behind an already-open panel.
          OverlayPortal(
            controller: _portalController,
            overlayChildBuilder: _buildOverlay,
            child: CompositedTransformTarget(
              link: _link,
              child: (widget.isLoading && !_open)
                  ? const FilterSkeletonContainer()
                  : _buildClosedField(context),
            ),
          ),
          if (!widget.enabled && widget.disabledHint != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                widget.disabledHint!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClosedField(BuildContext context) {
    final displayText = widget.value ?? widget.defaultValue;

    return GestureDetector(
      key: _fieldKey,
      onTap: widget.enabled ? _toggle : null,
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          enabled: widget.enabled,
          isDense: widget.isDense,
          visualDensity: widget.isDense ? VisualDensity.compact : null,
          contentPadding: !widget.isDense
              ? widget.icon != null ? EdgeInsets.zero : const EdgeInsets.only(left: 8)
              : EdgeInsets.fromLTRB(widget.icon != null ? 0 : 8, 10, 6, 10),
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
          errorText: widget.errorText,
          errorMaxLines: 10,
          errorStyle: Theme.of(
            context,
          ).textTheme.labelLarge?.apply(color: AppTheme.dangerColor),
        ),
        child: Text(
          displayText,
          style: Theme.of(context).textTheme.bodySmall,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context) {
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
              child: _SearchableDropdownPanel(
                maxHeight: _panelMaxHeightFor(context),
                defaultValue: widget.defaultValue,
                values: widget.values,
                selectedValue: widget.value,
                searchController: widget.searchController,
                searchHint: widget.searchHint,
                isLoading: widget.isLoading,
                hasMore: widget.hasMore,
                isLoadingMore: widget.isLoadingMore,
                onLoadMore: widget.onLoadMore,
                loadMoreLabel: widget.loadMoreLabel,
                filterLocally: widget.filterLocally,
                onSelected: _select,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Open panel ────────────────────────────────────────────────────────────

class _SearchableDropdownPanel extends StatefulWidget {
  final double maxHeight;
  final String defaultValue;
  final List<String>? values;
  final String? selectedValue;
  final TextEditingController? searchController;
  final String? searchHint;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final String loadMoreLabel;
  final bool filterLocally;
  final ValueChanged<String?> onSelected;

  const _SearchableDropdownPanel({
    required this.maxHeight,
    required this.defaultValue,
    this.values,
    this.selectedValue,
    this.searchController,
    this.searchHint,
    required this.isLoading,
    required this.hasMore,
    required this.isLoadingMore,
    this.onLoadMore,
    required this.loadMoreLabel,
    required this.filterLocally,
    required this.onSelected,
  });

  @override
  State<_SearchableDropdownPanel> createState() =>
      _SearchableDropdownPanelState();
}

class _SearchableDropdownPanelState extends State<_SearchableDropdownPanel> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchController = widget.searchController;
    final currentValue = widget.selectedValue ?? widget.defaultValue;

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (searchController != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: ListenableBuilder(
                  listenable: searchController,
                  builder: (context, _) => CustomTextFormField(
                    controller: searchController,
                    hint: widget.searchHint ?? 'Search',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffix: searchController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: () => searchController.clear(),
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    maxLines: 1,
                  ),
                ),
              ),
            Flexible(
              child: widget.filterLocally && searchController != null
                  ? ListenableBuilder(
                      listenable: searchController,
                      builder: (context, _) => _buildList(
                        context,
                        _rows(searchController.text),
                        currentValue,
                      ),
                    )
                  : _buildList(context, _rows(''), currentValue),
            ),
          ],
        ),
      ),
    );
  }

  /// The rows to show for [query]. The default ("All …") row is only offered
  /// while nothing is typed, and only filtered when [filterLocally] is on.
  List<String> _rows(String query) {
    final values = widget.values;
    final needle = widget.filterLocally ? query.trim().toLowerCase() : '';
    final includeDefaultRow =
        needle.isEmpty &&
        (values == null || !values.contains(widget.defaultValue));
    return <String>[
      if (includeDefaultRow) widget.defaultValue,
      ...?values?.where(
        (value) => needle.isEmpty || value.toLowerCase().contains(needle),
      ),
    ];
  }

  Widget _buildList(
    BuildContext context,
    List<String> rows,
    String currentValue,
  ) {
    if (widget.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Center(
          child: Text(
            'No options found',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Scrollbar(
      controller: _scrollController,
      child: ListView.builder(
        controller: _scrollController,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: rows.length + (widget.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= rows.length) {
            return _LoadMoreRow(
              isLoadingMore: widget.isLoadingMore,
              label: widget.loadMoreLabel,
              onTap: widget.isLoadingMore ? null : widget.onLoadMore,
            );
          }
          final row = rows[index];
          final isSelected = row == currentValue;
          return InkWell(
            onTap: () => widget.onSelected(row),
            child: Container(
              color: isSelected ? AppTheme.primaryColor.withAlpha(50) : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Text(row, style: Theme.of(context).textTheme.bodySmall),
            ),
          );
        },
      ),
    );
  }
}

class _LoadMoreRow extends StatelessWidget {
  final bool isLoadingMore;
  final String label;
  final VoidCallback? onTap;

  const _LoadMoreRow({
    required this.isLoadingMore,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoadingMore) ...[
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ] else ...[
              const Icon(
                Icons.expand_more_rounded,
                size: 18,
                color: AppTheme.primaryColor,
              ),
            ],
            const SizedBox(width: 8),
            Text(
              isLoadingMore ? 'Loading...' : label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
