import 'package:material_ui/material_ui.dart';

import 'searchable_dropdown.dart';

/// The item last picked through an [EntityFilterDropdown], remembered per
/// search controller.
///
/// Keyed weakly on the host's search [TextEditingController] rather than held
/// in the widget's own state: filter drawers / bottom sheets dispose their
/// dropdowns on close, but the controller is a field of the host screen's
/// `State`, so it (and this entry) survive until the screen itself goes away,
/// and are garbage-collected with it.
final Expando<_PickedItem> _pickedItems = Expando('EntityFilterDropdown pick');

class _PickedItem {
  final Object? id;
  final Object item;

  const _PickedItem(this.id, this.item);
}

/// The item last picked through the [EntityFilterDropdown] bound to
/// [controller] and its id, or null. Lets a screen put the pick in its
/// navigation snapshot: a server-searched pick is not in the loaded options, so
/// the dropdown could not show it again from the id alone.
({Object? id, Object item})? pickedFilterItem(
  TextEditingController controller,
) {
  final picked = _pickedItems[controller];
  return picked == null ? null : (id: picked.id, item: picked.item);
}

/// Seeds the pick of the dropdown bound to [controller], the counterpart of
/// [pickedFilterItem] when a screen restores a snapshot.
void rememberFilterPick(
  TextEditingController controller,
  Object? id,
  Object item,
) {
  _pickedItems[controller] = _PickedItem(id, item);
}

/// The picks of several dropdowns for a navigation snapshot, keyed by the
/// names the screen chooses. Null for a dropdown nothing was picked in.
Map<String, Object?> captureFilterPicks(
  Map<String, TextEditingController> controllers,
) => {
  for (final entry in controllers.entries)
    entry.key: pickedFilterItem(entry.value),
};

/// The counterpart of [captureFilterPicks]: seeds each controller's pick from
/// the `picks` entry of a restored snapshot (null or missing keys are skipped).
void restoreFilterPicks(
  Object? picks,
  Map<String, TextEditingController> controllers,
) {
  if (picks is! Map) return;
  for (final entry in controllers.entries) {
    final pick = picks[entry.key];
    if (pick is ({Object? id, Object item})) {
      rememberFilterPick(entry.value, pick.id, pick.item);
    }
  }
}

/// Generic single-select filter field bound to a list of typed items.
///
/// Consolidates the "match the picked display string back to the model /
/// extract its id" boilerplate that every filter dropdown in the app
/// repeats (company, location, department, project, etc.) on top of
/// [SearchableDropdown] — including its pagination ("Load More") support.
///
/// This is a "global reusable company filter" solution, since company
/// (and now location/department) filters all follow the identical
/// "pick by display text, resolve to id" shape, one generic widget covers
/// all of them instead of re-deriving matches by hand per feature.
///
/// Server-side search: pass a [searchController] that lives as long as the
/// host screen (a `State` field, not one created inside a drawer / sheet
/// builder), and give every dropdown its own. The picked item is remembered
/// against it, so the selection still displays after the host clears the
/// search (reloading [items] without the picked item) and after the drawer /
/// sheet holding the field is closed and reopened.
///
/// Fetch on open: pass [onOpen] to load [items] when the menu is tapped open
/// (driving [isLoading] while the request runs). For a source that supports
/// neither search nor pagination, also set [filterLocally] with a
/// [searchController] so the loaded [items] are searched in memory.
class EntityFilterDropdown<T> extends StatelessWidget {
  final String label;
  final IconData? icon;
  final double width;
  final bool isDense;
  final bool isRequired;
  final String defaultValue;
  final List<T> items;
  final String Function(T item) displayText;
  final Object? Function(T item) idOf;
  final Object? selectedId;
  final void Function(Object? id) onChanged;
  final TextEditingController? searchController;
  final String? searchHint;
  final bool enabled;
  final String? disabledHint;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final String loadMoreLabel;
  final bool filterLocally;
  final VoidCallback? onOpen;

  const EntityFilterDropdown({
    super.key,
    required this.label,
    this.icon,
    this.width = double.infinity,
    this.isDense = false,
    this.isRequired = false,
    required this.defaultValue,
    required this.items,
    required this.displayText,
    required this.idOf,
    this.selectedId,
    required this.onChanged,
    this.searchController,
    this.searchHint,
    this.enabled = true,
    this.disabledHint,
    this.isLoading = false,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.loadMoreLabel = 'Load More',
    this.filterLocally = false,
    this.onOpen,
  });

  /// [selectedId]'s item: from the loaded [items] when present, otherwise the
  /// remembered pick (see [_pickedItems]) if it is still the selected one.
  T? _resolveSelectedItem() {
    final id = selectedId;
    if (id == null) return null;
    for (final item in items) {
      if (idOf(item) == id) return item;
    }
    final controller = searchController;
    final picked = controller == null ? null : _pickedItems[controller];
    if (picked != null && picked.id == id) {
      final item = picked.item;
      if (item is T) return item as T;
    }
    return null;
  }

  void _remember(T? item) {
    final controller = searchController;
    if (controller == null) return;
    _pickedItems[controller] = item == null
        ? null
        : _PickedItem(idOf(item), item as Object);
  }

  @override
  Widget build(BuildContext context) {
    final values = items.map(displayText).toList(growable: false);
    final selectedItem = _resolveSelectedItem();

    return SearchableDropdown(
      label: label,
      icon: icon,
      width: width,
      isDense: isDense,
      isRequired: isRequired,
      defaultValue: defaultValue,
      selectedValue: selectedItem != null ? displayText(selectedItem) : null,
      values: values,
      searchController: searchController,
      searchHint: searchHint,
      enabled: enabled,
      disabledHint: disabledHint,
      isLoading: isLoading,
      hasMore: hasMore,
      isLoadingMore: isLoadingMore,
      onLoadMore: onLoadMore,
      loadMoreLabel: loadMoreLabel,
      filterLocally: filterLocally,
      onOpen: onOpen,
      onChanged: (value) {
        if (value == null) {
          _remember(null);
          onChanged(null);
          return;
        }
        T? match;
        for (final item in items) {
          if (displayText(item) == value) {
            match = item;
            break;
          }
        }
        _remember(match);
        onChanged(match != null ? idOf(match) : null);
      },
    );
  }
}
