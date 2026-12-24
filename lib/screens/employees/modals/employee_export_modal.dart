import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_export_models.dart';
import '../../../models/employee/employee_list_models.dart';
import '../../../providers/employeeProviders/employee_export_provider.dart';
import '../../../repositories/employeeRepositories/employee_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

/// The Export Employee Report sheet: a report type (the custom one lets the user
/// pick up to ten columns), an optional scope — locations, departments,
/// statuses and a hiring-date range; empty means all — and the PDF / Excel
/// buttons the user's permissions allow. The file is built by the server and
/// saved to the Downloads folder.
class EmployeeExportModal extends StatelessWidget {
  final int companyId;
  final String companyName;
  final Map<String, String> statusLabels;
  final bool canExportPdf;
  final bool canExportExcel;

  /// Where the list is already narrowed, so the report starts there.
  final List<EmployeeLocationOption> initialLocations;
  final List<EmployeeDepartmentOption> initialDepartments;
  final List<String> initialStatuses;

  const EmployeeExportModal({
    super.key,
    required this.companyId,
    required this.companyName,
    required this.statusLabels,
    required this.canExportPdf,
    required this.canExportExcel,
    this.initialLocations = const [],
    this.initialDepartments = const [],
    this.initialStatuses = const [],
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmployeeExportProvider(
        repository: context.read<EmployeeRepository>(),
        companyId: companyId,
        statusLabels: statusLabels,
        initialLocations: initialLocations,
        initialDepartments: initialDepartments,
        initialStatuses: initialStatuses,
      )..load(),
      child: _ExportForm(
        companyName: companyName,
        canExportPdf: canExportPdf,
        canExportExcel: canExportExcel,
      ),
    );
  }
}

class _ExportForm extends StatefulWidget {
  final String companyName;
  final bool canExportPdf;
  final bool canExportExcel;

  const _ExportForm({
    required this.companyName,
    required this.canExportPdf,
    required this.canExportExcel,
  });

  @override
  State<_ExportForm> createState() => _ExportFormState();
}

class _ExportFormState extends State<_ExportForm> {
  final _reportTypeSearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();
  final _startController = TextEditingController();
  final _endController = TextEditingController();

  Timer? _locationDebounce;
  Timer? _departmentDebounce;

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _reportTypeSearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  void _onLocationSearch(String value) {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<EmployeeExportProvider>().searchLocations(value);
      }
    });
  }

  void _onDepartmentSearch(String value) {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<EmployeeExportProvider>().searchDepartments(value);
      }
    });
  }

  Future<void> _pickDate({
    required DateTime? current,
    required DateTime first,
    required DateTime last,
    required TextEditingController controller,
    required void Function(DateTime?) onPicked,
  }) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? employeeToday(),
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    controller.text = employeeApiDate(picked);
    onPicked(picked);
  }

  Widget _dateField({
    required String label,
    required TextEditingController controller,
    required DateTime? value,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    return CustomTextFormField(
      controller: controller,
      label: label,
      hint: 'Any',
      isReadOnly: true,
      onTap: onTap,
      suffix: value == null
          ? null
          : IconButton(
              tooltip: 'Clear',
              onPressed: () {
                controller.clear();
                onClear();
              },
              icon: const Icon(Icons.close_rounded),
            ),
      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.file_download_outlined,
              title: 'Export Employee Report',
              onClose: () => Navigator.pop(context),
            ),
            _buildBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final provider = context.watch<EmployeeExportProvider>();
    final theme = Theme.of(context);

    if (provider.optionsStatus == DataUiStatus.initial ||
        provider.optionsStatus == DataUiStatus.loading) {
      return const SliverPadding(
        padding: EdgeInsets.symmetric(vertical: 16),
        sliver: SliverToBoxAdapter(child: SkeletonLoaderCard(height: 220)),
      );
    }
    if (provider.optionsStatus == DataUiStatus.error) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  provider.optionsError ?? 'Failed to load export options',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: provider.load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final busy = provider.isExporting;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          Text.rich(
            TextSpan(
              text: 'Generate and download an employee report for ',
              children: [
                TextSpan(
                  text: widget.companyName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<MapEntry<String, String>>(
            isRequired: true,
            label: 'Report Type',
            icon: Icons.description_outlined,
            defaultValue: 'Select Report Type',
            items: provider.reportTypes.entries.toList(),
            displayText: (entry) => entry.value,
            idOf: (entry) => entry.key,
            selectedId: provider.reportType,
            searchController: _reportTypeSearchController,
            filterLocally: true,
            onChanged: (id) {
              if (id != null) provider.setReportType(id as String);
              _reportTypeSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          if (provider.isCustom) ...[
            _CustomColumnPicker(provider: provider),
            const SizedBox(height: 16),
          ],

          MultiSelectSearchableDropdown<EmployeeLocationOption>(
            label: 'Locations (optional)',
            hint: 'All Locations',
            searchHint: 'Search locations by name or code...',
            options: provider.locationOptions,
            selectedItems: provider.locations,
            showItemSeparator: true,
            idOf: (location) => location.id,
            chipLabel: (location) => location.name,
            optionBuilder: (context, location, _) =>
                Text(location.label, style: theme.textTheme.labelLarge),
            onChanged: provider.setLocations,
            searchController: _locationSearchController,
            onSearchChanged: _onLocationSearch,
            hasMore: provider.locationsHasMore,
            isLoadingMore: provider.locationsLoadingMore,
            onLoadMore: provider.loadMoreLocations,
          ),
          const SizedBox(height: 16),

          MultiSelectSearchableDropdown<EmployeeDepartmentOption>(
            label: 'Departments (optional)',
            hint: 'All Departments',
            searchHint: 'Search departments by name or code...',
            options: provider.departmentOptions,
            selectedItems: provider.departments,
            showItemSeparator: true,
            idOf: (department) => department.id,
            chipLabel: (department) => department.name,
            optionBuilder: (context, department, _) =>
                Text(department.label, style: theme.textTheme.labelLarge),
            onChanged: provider.setDepartments,
            searchController: _departmentSearchController,
            onSearchChanged: _onDepartmentSearch,
            hasMore: provider.departmentsHasMore,
            isLoadingMore: provider.departmentsLoadingMore,
            onLoadMore: provider.loadMoreDepartments,
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Statuses (optional)',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (provider.statuses.isNotEmpty)
                TextButton(
                  onPressed: provider.clearStatuses,
                  child: const Text('Clear'),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final entry in _statusEntries(provider))
                FilterChip(
                  label: Text(entry.value),
                  selected: provider.statuses.contains(entry.key),
                  onSelected: (_) => provider.toggleStatus(entry.key),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              provider.statuses.isEmpty
                  ? 'All employee statuses are included'
                  : '${provider.statuses.length} selected',
              style: theme.textTheme.labelMedium,
            ),
          ),
          const SizedBox(height: 16),

          _dateField(
            label: 'Hiring Start Date',
            controller: _startController,
            value: provider.hiringStart,
            onTap: () => _pickDate(
              current: provider.hiringStart,
              first: DateTime(1970),
              last: provider.hiringEnd ?? DateTime(2100),
              controller: _startController,
              onPicked: provider.setHiringStart,
            ),
            onClear: () => provider.setHiringStart(null),
          ),
          const SizedBox(height: 16),
          _dateField(
            label: 'Hiring End Date',
            controller: _endController,
            value: provider.hiringEnd,
            onTap: () => _pickDate(
              current: provider.hiringEnd,
              first: provider.hiringStart ?? DateTime(1970),
              last: DateTime(2100),
              controller: _endController,
              onPicked: provider.setHiringEnd,
            ),
            onClear: () => provider.setHiringEnd(null),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: context.statusColors.fill(StatusTone.neutral),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                const Icon(Icons.info_outline_rounded, size: 18),
                Expanded(
                  child: Text(
                    'The file holds the employees that match what is chosen '
                    'above. Leave a scope empty to include everything.',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            spacing: 12,
            children: [
              if (widget.canExportPdf)
                Expanded(
                  child: _ExportButton(
                    label: 'Export PDF',
                    icon: Icons.picture_as_pdf_outlined,
                    loading:
                        provider.exportingFormat == EmployeeExportFormat.pdf,
                    onPressed: busy
                        ? null
                        : () => provider.export(EmployeeExportFormat.pdf),
                  ),
                ),
              if (widget.canExportExcel)
                Expanded(
                  child: _ExportButton(
                    label: 'Export Excel',
                    icon: Icons.table_chart_outlined,
                    loading:
                        provider.exportingFormat == EmployeeExportFormat.excel,
                    onPressed: busy
                        ? null
                        : () => provider.export(EmployeeExportFormat.excel),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// The status choices: the list's own labels, in the backend's order.
  Iterable<MapEntry<String, String>> _statusEntries(
    EmployeeExportProvider provider,
  ) => provider.statusLabels.entries;
}

class _ExportButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback? onPressed;

  const _ExportButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
      label: Text(label),
    );
  }
}

/// The custom report's column picker: what is chosen (in export order, with the
/// always-included columns named), a search over the catalogue and the
/// catalogue itself, grouped by employee table.
class _CustomColumnPicker extends StatefulWidget {
  final EmployeeExportProvider provider;

  const _CustomColumnPicker({required this.provider});

  @override
  State<_CustomColumnPicker> createState() => _CustomColumnPickerState();
}

class _CustomColumnPickerState extends State<_CustomColumnPicker> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<EmployeeCustomColumnGroup> _filtered(
    List<EmployeeCustomColumnGroup> groups,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return groups;
    final result = <EmployeeCustomColumnGroup>[];
    for (final group in groups) {
      if (group.label.toLowerCase().contains(query)) {
        result.add(group);
        continue;
      }
      final columns = group.columns
          .where((c) => c.label.toLowerCase().contains(query))
          .toList(growable: false);
      if (columns.isNotEmpty) {
        result.add(
          EmployeeCustomColumnGroup(
            key: group.key,
            label: group.label,
            columns: columns,
          ),
        );
      }
    }
    return result;
  }

  void _toggle(String key) {
    final ok = widget.provider.toggleColumn(key);
    if (!ok) {
      CustomToast.showToast(
        'A custom report can include at most '
        '${widget.provider.customColumns.maxColumns} columns',
        type: ToastType.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final theme = Theme.of(context);
    final options = provider.customColumns;
    final selected = provider.columns;
    final groups = _filtered(options.groups);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                const TextSpan(
                  text: 'Columns',
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppTheme.dangerColor),
                    ),
                  ],
                ),
                style: theme.textTheme.labelLarge,
              ),
            ),
            Text(
              '${selected.length} / ${options.maxColumns} selected',
              style: theme.textTheme.labelMedium?.copyWith(
                color: provider.limitReached
                    ? context.statusColors.text(StatusTone.warning)
                    : null,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final label in options.fixedColumns)
                Tooltip(
                  message: 'Always included',
                  child: Chip(
                    avatar: const Icon(Icons.lock_outline_rounded, size: 14),
                    label: Text(label),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              for (var i = 0; i < selected.length; i++)
                InputChip(
                  label: Text(
                    '${i + 1}. ${options.column(selected[i])?.label ?? selected[i]}',
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: options.groupLabelOf(selected[i]),
                  onDeleted: () => provider.toggleColumn(selected[i]),
                ),
              if (selected.isEmpty)
                Text(
                  'Pick columns below — they appear in the order you select them.',
                  style: theme.textTheme.labelMedium,
                ),
              if (selected.isNotEmpty)
                TextButton(
                  onPressed: provider.clearColumns,
                  child: const Text('Clear all'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CustomTextFormField(
          controller: _searchController,
          hint: 'Search columns (e.g. Bank Name, Blood Group)...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _searchController.clear,
                  icon: const Icon(Icons.close_rounded),
                ),
          maxLines: 1,
        ),
        const SizedBox(height: 4),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('No columns found', style: theme.textTheme.labelLarge),
          ),
        for (final group in groups)
          ExpansionTile(
            // Searching opens every group that still has a match.
            key: PageStorageKey(
              '${group.key}-${_searchController.text.isNotEmpty}',
            ),
            initiallyExpanded: _searchController.text.isNotEmpty,
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: Text(group.shortLabel, style: theme.textTheme.bodySmall),
            children: [
              for (final column in group.columns)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(column.label, style: theme.textTheme.labelLarge),
                  value: selected.contains(column.key),
                  // Past the limit only a chosen column can still be toggled.
                  onChanged:
                      !selected.contains(column.key) && provider.limitReached
                      ? null
                      : (_) => _toggle(column.key),
                ),
            ],
          ),
      ],
    );
  }
}
