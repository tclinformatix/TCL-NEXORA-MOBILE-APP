import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/businessCompany/employee_id_settings_models.dart';
import '../../../providers/businessCompanyProviders/employee_id_tools_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'employee_id_settings_utils.dart';

/// The location and department pickers of the ID tools, read from the nearest
/// [EmployeeIdToolsProvider]. Both page ("Load More") and search on the server;
/// the department is optional.
class EmployeeIdScopePickers extends StatefulWidget {
  /// Disables both pickers while a tool is running.
  final bool enabled;

  /// The department picker's label, which the analysis sheet words differently.
  final String departmentLabel;

  const EmployeeIdScopePickers({
    super.key,
    this.enabled = true,
    this.departmentLabel = 'Department (optional)',
  });

  @override
  State<EmployeeIdScopePickers> createState() => _EmployeeIdScopePickersState();
}

class _EmployeeIdScopePickersState extends State<EmployeeIdScopePickers> {
  static const Duration _searchDelay = Duration(milliseconds: 400);

  // One controller per dropdown, owned by this State (see
  // `EntityFilterDropdown`): the pick is remembered against it.
  final _locationSearch = TextEditingController();
  final _departmentSearch = TextEditingController();

  Timer? _locationDebounce;
  Timer? _departmentDebounce;
  String _lastLocationQuery = '';
  String _lastDepartmentQuery = '';

  @override
  void initState() {
    super.initState();
    _locationSearch.addListener(_onLocationSearchChanged);
    _departmentSearch.addListener(_onDepartmentSearchChanged);
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _locationSearch.removeListener(_onLocationSearchChanged);
    _departmentSearch.removeListener(_onDepartmentSearchChanged);
    _locationSearch.dispose();
    _departmentSearch.dispose();
    super.dispose();
  }

  // The dropdown has no search callback, so the controller is listened to. The
  // host clearing it after a pick fires this too; an unchanged query is skipped
  // so a pick does not re-request the same page.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _locationSearch.text.trim();
      if (query == _lastLocationQuery) return;
      _lastLocationQuery = query;
      context.read<EmployeeIdToolsProvider>().searchLocations(query);
    });
  }

  void _onDepartmentSearchChanged() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _departmentSearch.text.trim();
      if (query == _lastDepartmentQuery) return;
      _lastDepartmentQuery = query;
      context.read<EmployeeIdToolsProvider>().searchDepartments(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tools = context.watch<EmployeeIdToolsProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        EntityFilterDropdown<EmployeeIdLocationOption>(
          label: 'Location / Branch',
          icon: Icons.location_on_outlined,
          isRequired: true,
          defaultValue: 'Select Location',
          items: tools.locations,
          displayText: (l) => l.label,
          idOf: (l) => l.id,
          selectedId: tools.locationId,
          searchController: _locationSearch,
          enabled: widget.enabled,
          hasMore: tools.locationsHasMore,
          isLoadingMore: tools.locationsLoadingMore,
          onLoadMore: tools.loadMoreLocations,
          onChanged: (value) {
            // A location is required, so clearing it keeps the current one.
            tools.selectLocation(value as int?);
            _locationSearch.clear();
          },
        ),
        EntityFilterDropdown<EmployeeIdDepartmentOption>(
          label: widget.departmentLabel,
          icon: Icons.account_tree_outlined,
          defaultValue: 'No department',
          items: tools.departments,
          displayText: (d) => d.label,
          idOf: (d) => d.id,
          selectedId: tools.departmentId,
          searchController: _departmentSearch,
          enabled: widget.enabled,
          hasMore: tools.departmentsHasMore,
          isLoadingMore: tools.departmentsLoadingMore,
          onLoadMore: tools.loadMoreDepartments,
          onChanged: (value) {
            tools.selectDepartment(value as int?);
            _departmentSearch.clear();
          },
        ),
      ],
    );
  }
}

/// An ID shown large, in monospace, with a button that copies it.
class EmployeeIdBanner extends StatelessWidget {
  final String caption;
  final String employeeId;
  final Color color;
  final IconData icon;

  /// A small line under the ID (what the ID is for).
  final String? note;

  /// Whether the ID can be copied (not for the form's made-up sample).
  final bool showCopy;

  const EmployeeIdBanner({
    super.key,
    required this.caption,
    required this.employeeId,
    required this.color,
    required this.icon,
    this.note,
    this.showCopy = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withAlpha(90)),
        ),
      ),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, color: color),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(caption, style: theme.textTheme.labelLarge),
                SelectableText(
                  employeeId.isEmpty ? '—' : employeeId,
                  key: const ValueKey('employee-id-value'),
                  style: employeeIdTextStyle(
                    context,
                    base: theme.textTheme.titleMedium,
                  )?.copyWith(color: color),
                ),
                if (note != null)
                  Text(note!, style: theme.textTheme.labelMedium),
              ],
            ),
          ),
          if (showCopy && employeeId.isNotEmpty)
            IconButton(
              tooltip: 'Copy ID',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: employeeId));
                CustomToast.showToast(
                  'Employee ID copied to clipboard',
                  type: ToastType.success,
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
        ],
      ),
    );
  }
}

/// Try the settings out: pick a location (and department), then preview the
/// next ID or generate it. Reads the nearest [EmployeeIdToolsProvider], whose
/// `loadOptions` the host starts.
class EmployeeIdSandboxPanel extends StatelessWidget {
  final bool showPreview;
  final bool showGenerate;

  const EmployeeIdSandboxPanel({
    super.key,
    this.showPreview = true,
    this.showGenerate = true,
  });

  @override
  Widget build(BuildContext context) {
    final tools = context.watch<EmployeeIdToolsProvider>();

    if (tools.optionsStatus == DataUiStatus.initial ||
        tools.optionsStatus == DataUiStatus.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (tools.optionsStatus == DataUiStatus.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedErrorCard(
            icon: Icons.error_outline_rounded,
            message: tools.optionsError ?? 'Failed to load the locations',
            isExpanded: true,
          ),
          TextButton.icon(
            key: const ValueKey('employee-id-options-retry'),
            onPressed: tools.loadOptions,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      );
    }
    if (tools.locations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'This company has no locations you can use yet, so there is '
          'nothing to preview an ID for.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    final busy = tools.isBusy;
    final previewing = tools.previewStatus == DataUiStatus.loading;
    final generating = tools.generateStatus == DataUiStatus.loading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        EmployeeIdScopePickers(enabled: !busy),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            if (showPreview)
              OutlinedButton.icon(
                style: employeeIdDenseButtonStyle(context),
                key: const ValueKey('employee-id-preview-button'),
                onPressed: busy || tools.locationId == null
                    ? null
                    : tools.runPreview,
                icon: previewing
                    ? const EmployeeIdButtonSpinner()
                    : const Icon(Icons.visibility_outlined),
                label: const Text('Test Preview'),
              ),
            if (showGenerate)
              ElevatedButton.icon(
                style: employeeIdDenseButtonStyle(context),
                key: const ValueKey('employee-id-generate-button'),
                onPressed: busy || tools.locationId == null
                    ? null
                    : tools.runGenerate,
                icon: generating
                    ? const EmployeeIdButtonSpinner()
                    : const Icon(Icons.auto_fix_high_rounded),
                label: const Text('Generate ID'),
              ),
          ],
        ),
        if (tools.generated != null)
          _generatedResult(context, tools.generated!),
        if (tools.preview != null) _previewResult(context, tools.preview!),
      ],
    );
  }

  Widget _generatedResult(
    BuildContext context,
    EmployeeIdGenerateResult result,
  ) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    return Column(
      key: const ValueKey('employee-id-generated'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        EmployeeIdBanner(
          caption: 'Next available ID',
          employeeId: result.employeeId,
          color: Colors.green,
          icon: Icons.check_circle_outline_rounded,
          note: 'Not reserved until an employee is saved with it.',
        ),
        Wrap(
          spacing: 24,
          runSpacing: 2,
          children: [
            TitleValueText(
              title: 'Location:',
              value: result.location.isEmpty ? '—' : result.location,
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Department:',
              value: result.department ?? 'None',
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Company:',
              value: result.company.isEmpty ? '—' : result.company,
              style: labelStyle,
            ),
          ],
        ),
      ],
    );
  }

  Widget _previewResult(BuildContext context, EmployeeIdPreviewResult result) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    String prefix(String value) => value.isEmpty ? '—' : value;
    return Column(
      key: const ValueKey('employee-id-previewed'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        EmployeeIdBanner(
          caption: 'Projected next ID',
          employeeId: result.previewId,
          color: Colors.blue,
          icon: Icons.visibility_outlined,
        ),
        Wrap(
          spacing: 24,
          runSpacing: 2,
          children: [
            TitleValueText(
              title: 'Next number:',
              value: '#${result.nextNumber}',
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Company prefix:',
              value: prefix(result.companyPrefix),
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Location prefix:',
              value: prefix(result.locationPrefix),
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Department prefix:',
              value: prefix(result.departmentPrefix),
              style: labelStyle,
            ),
            TitleValueText(
              title: 'Existing IDs on this prefix:',
              value:
                  '${result.matchingCount} (highest #${result.highestNumber})',
              style: labelStyle,
            ),
          ],
        ),
      ],
    );
  }
}

/// The spinner that replaces a button's icon while its action runs.
class EmployeeIdButtonSpinner extends StatelessWidget {
  const EmployeeIdButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 14,
      height: 14,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
