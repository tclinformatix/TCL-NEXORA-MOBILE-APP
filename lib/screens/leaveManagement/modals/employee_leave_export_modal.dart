import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

class EmployeeLeaveExportSummaryModal extends StatefulWidget {
  final int? defaultCompanyId;

  const EmployeeLeaveExportSummaryModal({super.key, this.defaultCompanyId});

  @override
  State<EmployeeLeaveExportSummaryModal> createState() =>
      _EmployeeLeaveExportSummaryModalState();
}

class _EmployeeLeaveExportSummaryModalState
    extends State<EmployeeLeaveExportSummaryModal> {
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _specificDateController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  int? _companyId;
  String? _status;
  DateTime? _specificDate;
  DateTime? _startDate;
  DateTime? _endDate;
  List<EmployeeLeaveLocationModel> _selectedLocations = const [];
  Timer? _locationSearchDebounce;

  @override
  void initState() {
    super.initState();
    final provider = context.read<EmployeeLeaveManagementProvider>();
    _companyId = widget.defaultCompanyId ?? provider.companies.firstOrNull?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _companyId;
      if (mounted && companyId != null) {
        provider.prepareExportLocations(companyId);
      }
    });
  }

  @override
  void dispose() {
    _locationSearchDebounce?.cancel();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _specificDateController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  String _apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  void _searchLocations(String query) {
    _locationSearchDebounce?.cancel();
    _locationSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().searchExportLocations(
        query,
      );
    });
  }

  Future<DateTime?> _pickDate(DateTime initialDate) {
    return showAppDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _changeCompany(int? companyId) async {
    if (companyId == null || companyId == _companyId) return;
    setState(() {
      _companyId = companyId;
      _selectedLocations = const [];
      _locationSearchController.clear();
    });
    await context
        .read<EmployeeLeaveManagementProvider>()
        .prepareExportLocations(companyId);
  }

  Future<void> _download(EmployeeLeaveManagementProvider provider) async {
    final companyId = _companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Select a company before exporting',
        type: ToastType.warning,
      );
      return;
    }
    final startDate = _startDate;
    final endDate = _endDate;
    if (_specificDate == null) {
      if (startDate == null || endDate == null) {
        CustomToast.showToast(
          'Select a specific date or both start and end dates',
          type: ToastType.warning,
        );
        return;
      }
      if (startDate.isAfter(endDate)) {
        CustomToast.showToast(
          'Start date cannot be after end date',
          type: ToastType.warning,
        );
        return;
      }
    }

    final result = await provider.downloadLeaveSummary(
      companyId: companyId,
      selectedDate: _specificDate == null ? null : _apiDate(_specificDate!),
      startDate: _specificDate == null ? _apiDate(startDate!) : null,
      endDate: _specificDate == null ? _apiDate(endDate!) : null,
      leaveStatus: _status,
      locationIds: _selectedLocations
          .map((location) => location.id)
          .toList(growable: false),
    );
    if (result != null && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EmployeeLeaveManagementProvider>(
      builder: (context, provider, _) {
        final isDownloading = provider.exportStatus == DataUiStatus.loading;
        final rangeEnabled = _specificDate == null;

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
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'Export Leave Request Summary',
                  onClose: () => Navigator.pop(context),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
                          isRequired: true,
                          items: provider.companies,
                          displayText: (company) => company.name,
                          idOf: (company) => company.id,
                          selectedId: _companyId,
                          searchController: _companySearchController,
                          onChanged: (id) => _changeCompany(id as int?),
                        ),
                        const SizedBox(height: 16),
                        CustomTextFormField(
                          controller: _specificDateController,
                          label: 'Specific Date (Optional)',
                          hint: 'Select date',
                          isReadOnly: true,
                          suffixIcon: _specificDate == null
                              ? const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                )
                              : IconButton(
                                  tooltip: 'Clear date',
                                  onPressed: () => setState(() {
                                    _specificDate = null;
                                    _specificDateController.clear();
                                  }),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                ),
                          onTap: () async {
                            final picked = await _pickDate(
                              _specificDate ?? DateTime.now(),
                            );
                            if (picked == null) return;
                            setState(() {
                              _specificDate = picked;
                              _specificDateController.text = _apiDate(picked);
                            });
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Leave blank to filter by the date range below.',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final stacked = constraints.maxWidth < 520;
                            final startField = CustomTextFormField(
                              controller: _startDateController,
                              label: 'Start Date',
                              hint: 'Select date',
                              enabled: rangeEnabled,
                              isReadOnly: true,
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                              onTap: () async {
                                final picked = await _pickDate(
                                  _startDate ?? _endDate ?? DateTime.now(),
                                );
                                if (picked == null) return;
                                setState(() {
                                  _startDate = picked;
                                  _startDateController.text = _apiDate(picked);
                                });
                              },
                            );
                            final endField = CustomTextFormField(
                              controller: _endDateController,
                              label: 'End Date',
                              hint: 'Select date',
                              enabled: rangeEnabled,
                              isReadOnly: true,
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                              onTap: () async {
                                final picked = await _pickDate(
                                  _endDate ?? _startDate ?? DateTime.now(),
                                );
                                if (picked == null) return;
                                setState(() {
                                  _endDate = picked;
                                  _endDateController.text = _apiDate(picked);
                                });
                              },
                            );
                            if (stacked) {
                              return Column(
                                children: [
                                  startField,
                                  const SizedBox(height: 16),
                                  endField,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: startField),
                                const SizedBox(width: 16),
                                Expanded(child: endField),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        EntityFilterDropdown<EmployeeLeaveStatusOption>(
                          label: 'Leave Status',
                          icon: Icons.rule_rounded,
                          defaultValue: 'All Statuses (Optional)',
                          items: provider.statusOptions,
                          displayText: (status) => status.label,
                          idOf: (status) => status.key,
                          selectedId: _status,
                          onChanged: (value) =>
                              setState(() => _status = value as String?),
                        ),
                        const SizedBox(height: 16),
                        MultiSelectSearchableDropdown<
                          EmployeeLeaveLocationModel
                        >(
                          label: 'Locations',
                          icon: Icons.location_on_outlined,
                          hint: 'All locations included by default',
                          searchHint: 'Search locations by name or code...',
                          options: provider.exportLocations,
                          selectedItems: _selectedLocations,
                          showItemSeparator: true,
                          idOf: (location) => location.id,
                          chipLabel: (location) => location.displayName,
                          optionBuilder: (context, location, _) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                location.name,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              if (location.locationCode.isNotEmpty)
                                Text(
                                  location.locationCode,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelMedium,
                                ),
                            ],
                          ),
                          onChanged: (locations) =>
                              setState(() => _selectedLocations = locations),
                          searchController: _locationSearchController,
                          onSearchChanged: _searchLocations,
                          isLoading: provider.exportLocationsLoading,
                          hasMore: provider.exportLocationsHasMore,
                          isLoadingMore: provider.exportLocationsLoadingMore,
                          onLoadMore: provider.loadMoreExportLocations,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Leave empty to include every location.',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        if (provider.exportError != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            provider.exportError!,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: AppTheme.dangerColor),
                          ),
                        ],
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: isDownloading
                              ? null
                              : () => _download(provider),
                          icon: isDownloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.download_rounded),
                          label: Text(
                            isDownloading
                                ? 'Preparing Summary...'
                                : 'Download Summary PDF',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
