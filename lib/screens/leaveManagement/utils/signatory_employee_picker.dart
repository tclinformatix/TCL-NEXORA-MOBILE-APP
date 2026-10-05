import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/signatory_layer_models.dart';
import '../../../models/utils_paginated_list_model.dart';
import '../../../providers/leaveManagementProviders/paged_option_list.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';

/// Multi-select employee picker for the signatory forms.
///
/// Owns its search text and pagination (server-side via `employee_search`),
/// seeded with [initialPage] — the first page batched into the form's initial
/// utils call. Keeping that state per picker matters in bulk create, where one
/// picker per layer would otherwise share (and corrupt) a single option list.
class SignatoryEmployeePicker extends StatefulWidget {
  final String label;
  final String hint;
  final bool isRequired;
  final bool enabled;

  /// True while the form's initial options are still loading.
  final bool isLoading;
  final String? disabledHint;
  final UtilsPaginatedList<SignatoryLayerEmployeeModel> initialPage;
  final PagedOptionFetcher<SignatoryLayerEmployeeModel> fetchPage;
  final List<SignatoryLayerEmployeeModel> selected;
  final ValueChanged<List<SignatoryLayerEmployeeModel>> onChanged;

  const SignatoryEmployeePicker({
    super.key,
    this.label = 'Signatories',
    this.hint = 'Search and select signatories…',
    this.isRequired = false,
    this.enabled = true,
    this.isLoading = false,
    this.disabledHint,
    required this.initialPage,
    required this.fetchPage,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<SignatoryEmployeePicker> createState() =>
      _SignatoryEmployeePickerState();
}

class _SignatoryEmployeePickerState extends State<SignatoryEmployeePicker> {
  final _searchController = TextEditingController();
  final _options = PagedOptionList<SignatoryLayerEmployeeModel>();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _options.setPage(widget.initialPage);
  }

  @override
  void didUpdateWidget(covariant SignatoryEmployeePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new seed page means the form reloaded (e.g. the company changed).
    if (!identical(oldWidget.initialPage, widget.initialPage)) {
      _searchDebounce?.cancel();
      _searchController.clear();
      _options.reset();
      _options.setPage(widget.initialPage);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _options.search(query, widget.fetchPage, _refresh);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MultiSelectSearchableDropdown<SignatoryLayerEmployeeModel>(
      label: widget.label,
      isRequired: widget.isRequired,
      enabled: widget.enabled,
      hint: widget.hint,
      searchHint: 'Search by employee name or ID…',
      disabledHint: widget.disabledHint,
      isLoading: widget.isLoading,
      options: _options.items,
      selectedItems: widget.selected,
      idOf: (employee) => employee.employeeId,
      chipLabel: (employee) =>
          employee.name.isEmpty ? employee.employeeId : employee.name,
      searchController: _searchController,
      onSearchChanged: _onSearchChanged,
      hasMore: _options.hasMore,
      isLoadingMore: _options.isLoadingMore,
      onLoadMore: () => _options.loadMore(widget.fetchPage, _refresh),
      onChanged: widget.onChanged,
      optionBuilder: (context, employee, _) {
        final details = [
          'ID: ${employee.employeeId}',
          if (employee.subtitle.isNotEmpty) employee.subtitle,
        ].join(' • ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              employee.name.isEmpty ? employee.employeeId : employee.name,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(details, style: theme.textTheme.labelMedium),
          ],
        );
      },
    );
  }
}
