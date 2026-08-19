import 'package:flutter/material.dart';

import 'searchable_dropdown.dart';

/// Generic single-select filter field bound to a list of typed items.
///
/// Consolidates the "match the picked display string back to the model /
/// extract its id" boilerplate that every filter dropdown in the app
/// repeats (company, location, department, project, etc.) on top of
/// [SearchableDropdown] — including its pagination ("Load More") support.
///
/// This is the "global reusable company filter" solution referenced in
/// `lib/screens/attendance/new_utils_and_filter_doc.txt`: since company
/// (and now location/department) filters all follow the identical
/// "pick by display text, resolve to id" shape, one generic widget covers
/// all of them instead of re-deriving matches by hand per feature.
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
  });

  @override
  Widget build(BuildContext context) {
    final values = items.map(displayText).toList(growable: false);

    T? selectedItem;
    final id = selectedId;
    if (id != null) {
      for (final item in items) {
        if (idOf(item) == id) {
          selectedItem = item;
          break;
        }
      }
    }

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
      onChanged: (value) {
        if (value == null) {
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
        onChanged(match != null ? idOf(match) : null);
      },
    );
  }
}
