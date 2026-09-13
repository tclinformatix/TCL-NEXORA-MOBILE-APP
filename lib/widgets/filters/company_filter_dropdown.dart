import 'package:flutter/material.dart';

import 'entity_filter_dropdown.dart';

/// Specialized [EntityFilterDropdown] for the company selector present in
/// nearly every feature's filter drawer (and often its create/update forms
/// too) — the "global reusable company filter" referenced in
/// `lib/screens/attendance/new_utils_and_filter_doc.txt`.
///
/// Company lists always come from the unpaginated `static` utils flag, so
/// "only one loaded" reliably means "only one exists" — unlike paginated
/// entities (location/department/etc.), where that assumption doesn't
/// hold. That's why this disable-when-single behavior lives in its own
/// widget instead of being a flag on the generic [EntityFilterDropdown]:
/// baking `enabled: items.length > 1` into the generic widget would
/// incorrectly disable a paginated dropdown just because only one item has
/// loaded on the current page so far.
///
/// This only handles disabling the field once there's a single option —
/// actually auto-*selecting* that option is still each provider's job on
/// first utils load (see WorkshiftsProvider.fetchUtils /
/// AttendanceSettingsProvider.fetchUtils for the "fetch companies, select
/// first" two-step pattern this pairs with; a widget has no business
/// mutating provider state as a side effect of building).
class CompanyFilterDropdown<T> extends StatelessWidget {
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
  final bool isLoading;
  final String? disabledHint;
  final bool enabled;

  const CompanyFilterDropdown({
    super.key,
    this.label = 'Company',
    this.icon = Icons.apartment_rounded,
    this.width = double.infinity,
    this.isDense = false,
    this.isRequired = false,
    this.defaultValue = 'Select Company',
    required this.items,
    required this.displayText,
    required this.idOf,
    this.selectedId,
    required this.onChanged,
    this.searchController,
    this.searchHint,
    this.isLoading = false,
    this.disabledHint,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return EntityFilterDropdown<T>(
      label: label,
      icon: icon,
      width: width,
      isDense: isDense,
      isRequired: isRequired,
      defaultValue: defaultValue,
      items: items,
      displayText: displayText,
      idOf: idOf,
      selectedId: selectedId,
      onChanged: onChanged,
      searchController: searchController,
      searchHint: searchHint,
      enabled: enabled && items.length > 1,
      isLoading: isLoading,
      disabledHint: disabledHint,
    );
  }
}
