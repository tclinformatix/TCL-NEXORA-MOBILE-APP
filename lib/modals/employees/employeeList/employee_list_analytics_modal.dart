import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/businessCompanyProviders/business_company_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_newcomer_termination_analytics_provider.dart';
import 'package:nexora/utils/form_validators.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:provider/provider.dart';

import '../../../models/company_location_model.dart';
import '../../../models/company_model.dart';
import '../../../widgets/filters/search_filter_dropdown.dart';

class EmployeeListAnalyticsModal extends StatefulWidget {
  const EmployeeListAnalyticsModal({super.key});

  @override
  State<EmployeeListAnalyticsModal> createState() => _EmployeeListAnalyticsModalState();
}

class _EmployeeListAnalyticsModalState extends State<EmployeeListAnalyticsModal> {
  final TextEditingController startDateController = TextEditingController();
  final TextEditingController endDateController = TextEditingController();

  final TextEditingController _newcomersSearchController = TextEditingController();
  final TextEditingController _separationsSearchController = TextEditingController();

  final GlobalKey _resultsKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    final provider = context.read<EmployeeNewcomerTerminationAnalyticsProvider>();
    provider.initAnalyticsIfNeeded();

    startDateController.text = provider.analyticsStartDateDisplay ?? '';
    endDateController.text = provider.analyticsEndDateDisplay ?? '';

    _newcomersSearchController.text = provider.analyticsNewcomersSearchQuery;
    _separationsSearchController.text = provider.analyticsSeparationsSearchQuery;
    super.initState();
  }

  @override
  void dispose() {
    startDateController.dispose();
    endDateController.dispose();
    _newcomersSearchController.dispose();
    _separationsSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _generateReport() async {
    if (!_formKey.currentState!.validate()) return;

    await context.read<EmployeeNewcomerTerminationAnalyticsProvider>().generateEmployeeAnalyticsReport();
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final resultsContext = _resultsKey.currentContext;
      if (resultsContext == null) return;
      Scrollable.ensureVisible(
        resultsContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final businessProvider = context.watch<BusinessCompanyProvider>();
    final allCompanies = businessProvider.companies;
    final allLocations = businessProvider.locations;

    final analyticsCompanyId = context.select<EmployeeNewcomerTerminationAnalyticsProvider, int?>((p) => p.analyticsCompanyId);
    final analyticsLocationId = context.select<EmployeeNewcomerTerminationAnalyticsProvider, int?>((p) => p.analyticsLocationId);

    final companyValues = allCompanies
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final filteredLocations = analyticsCompanyId == null
        ? allLocations
        : allLocations.where((l) => l.companyId == analyticsCompanyId).toList();

    final locationValues = filteredLocations
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: NestedScrollView(
        controller: _scrollController,
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          ModalHeaderSliverAppBar(
            icon: Icons.analytics_rounded,
            title: 'Employee Newcomer & Termination Analytics',
            onClose: () {
              Navigator.pop(context);
            },
          ),
        ],
        body: ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 10),
            const _AnalyticsOverviewCard(),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: _DateRangeRow(
                startDateController: startDateController,
                endDateController: endDateController,
                onPickStartDate: () async {
                  final provider = context.read<EmployeeNewcomerTerminationAnalyticsProvider>();
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2022).toLocal(),
                    lastDate: DateTime(2030).toLocal(),
                    initialDate: DateTime.now().toLocal(),
                    helpText: 'Start Date',
                  );
                  if (picked == null) return;
                  if (!mounted) return;
                  provider.setAnalyticsStartDate(picked);
                  startDateController.text = DateFormat('dd-MM-yyyy').format(picked);
                },
                onPickEndDate: () async {
                  final provider = context.read<EmployeeNewcomerTerminationAnalyticsProvider>();
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2022).toLocal(),
                    lastDate: DateTime(2030).toLocal(),
                    initialDate: DateTime.now().toLocal(),
                    helpText: 'End Date',
                  );
                  if (picked == null) return;
                  if (!mounted) return;
                  provider.setAnalyticsEndDate(picked);
                  endDateController.text = DateFormat('dd-MM-yyyy').format(picked);
                },
              ),
            ),
            const SizedBox(height: 16),
            _CompanyLocationFilters(
              allCompanies: allCompanies,
              allLocations: allLocations,
              companyValues: companyValues,
              locationValues: locationValues,
              selectedCompanyId: analyticsCompanyId,
              selectedLocationId: analyticsLocationId,
              filteredLocations: filteredLocations,
            ),
            const SizedBox(height: 20),
            Text('Employee Status Filters', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Consumer<EmployeeNewcomerTerminationAnalyticsProvider>(
              builder: (context, provider, _) {
                final selectedFilters = provider.analyticsEmployeeStatusFilters;
                return Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.start,
                  children: [
                    ...selectedFilters.keys.map((filter) {
                      return FilterChip(
                        label: Text(filter),
                        selected: selectedFilters[filter] ?? false,
                        selectedColor: Colors.teal.shade700.withAlpha(100),
                        onSelected: (value) {
                          context.read<EmployeeNewcomerTerminationAnalyticsProvider>().toggleAnalyticsEmployeeStatusFilter(filter, value);
                        },
                      );
                    }),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              '*Leave unselected to include all statuses',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 20),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: context.select<EmployeeNewcomerTerminationAnalyticsProvider, bool>((p) => p.analyticsIncludeNewcomers),
              title: Text(
                'Include Newcomers',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              onChanged: (value) {
                context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsIncludeNewcomers(value ?? false);
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: context.select<EmployeeNewcomerTerminationAnalyticsProvider, bool>((p) => p.analyticsIncludeSeparations),
              title: Text(
                'Include Separations (Resignations/Terminations)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              onChanged: (value) {
                context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsIncludeSeparations(value ?? false);
              },
            ),
            const SizedBox(height: 20),
            Selector<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>(
              selector: (_, p) => p.analyticsStatus,
              builder: (context, status, _) {
                return ElevatedButton.icon(
                  onPressed: status == EmployeeAnalyticsStatus.loading ? null : _generateReport,
                  icon: const Icon(Icons.analytics_outlined),
                  label: Text(
                    'Generate Report',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              },
            ),
            Selector<EmployeeNewcomerTerminationAnalyticsProvider, bool>(
              key: _resultsKey,
              selector: (_, p) => p.analyticsReportRequested,
              builder: (context, requested, _) {
                if (!requested) return const SizedBox.shrink();
                return const _AnalyticsResultsHeader();
              },
            ),
            Selector<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>(
              selector: (_, p) => p.analyticsStatus,
              builder: (context, status, _) {
                if (status == EmployeeAnalyticsStatus.loading) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            Selector<EmployeeNewcomerTerminationAnalyticsProvider, String?>(
              selector: (_, p) => p.analyticsErrorMessage,
              builder: (context, error, _) {
                if (error == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(error, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ElevatedButton(
                          onPressed: _generateReport,
                          child: const Text('Retry'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            Selector<EmployeeNewcomerTerminationAnalyticsProvider, Map<String, dynamic>?>(
              selector: (_, p) => p.analyticsReport,
              builder: (context, report, _) {
                final status = context.select<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>((p) => p.analyticsStatus);
                if (status == EmployeeAnalyticsStatus.loading) return const SizedBox.shrink();
                if (context.select<EmployeeNewcomerTerminationAnalyticsProvider, String?>((p) => p.analyticsErrorMessage) != null) {
                  return const SizedBox.shrink();
                }
                if (context.select<EmployeeNewcomerTerminationAnalyticsProvider, bool>((p) => p.analyticsReportRequested) && report == null) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('No report data', style: Theme.of(context).textTheme.labelLarge),
                  );
                }
                if (report == null) return const SizedBox.shrink();
                return _AnalyticsReportBody(
                  report: report,
                  newcomersSearchController: _newcomersSearchController,
                  separationsSearchController: _separationsSearchController,
                  onNewcomersQueryChanged: (q) => context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsNewcomersSearchQuery(q),
                  onSeparationsQueryChanged: (q) => context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsSeparationsSearchQuery(q),
                );
              },
            ),
            const SizedBox(height: 24)
          ],
        ),
        // slivers: [
        //   const SliverToBoxAdapter(
        //     child: Column(
        //       crossAxisAlignment: CrossAxisAlignment.start,
        //       children: [
        //         _ModalHeader(),
        //         Divider(height: 20),
        //         _AnalyticsOverviewCard(),
        //         SizedBox(height: 20),
        //       ],
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Column(
        //       children: [
        //         Form(
        //           key: _formKey,
        //           child: _DateRangeRow(
        //             startDateController: startDateController,
        //             endDateController: endDateController,
        //             onPickStartDate: () async {
        //               final provider = context.read<EmployeeNewcomerTerminationAnalyticsProvider>();
        //               final picked = await showDatePicker(
        //                 context: context,
        //                 firstDate: DateTime(2022),
        //                 lastDate: DateTime(2030),
        //                 initialDate: DateTime.now(),
        //                 helpText: 'Start Date',
        //               );
        //               if (picked == null) return;
        //               if (!mounted) return;
        //               provider.setAnalyticsStartDate(picked);
        //               startDateController.text = DateFormat('dd-MM-yyyy').format(picked);
        //             },
        //             onPickEndDate: () async {
        //               final provider = context.read<EmployeeNewcomerTerminationAnalyticsProvider>();
        //               final picked = await showDatePicker(
        //                 context: context,
        //                 firstDate: DateTime(2022),
        //                 lastDate: DateTime(2030),
        //                 initialDate: DateTime.now(),
        //                 helpText: 'End Date',
        //               );
        //               if (picked == null) return;
        //               if (!mounted) return;
        //               provider.setAnalyticsEndDate(picked);
        //               endDateController.text = DateFormat('dd-MM-yyyy').format(picked);
        //             },
        //           ),
        //         ),
        //         const SizedBox(height: 16),
        //         _CompanyLocationFilters(
        //           allCompanies: allCompanies,
        //           allLocations: allLocations,
        //           companyValues: companyValues,
        //           locationValues: locationValues,
        //           selectedCompanyId: analyticsCompanyId,
        //           selectedLocationId: analyticsLocationId,
        //           filteredLocations: filteredLocations,
        //         ),
        //         const SizedBox(height: 20),
        //       ],
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Column(
        //       crossAxisAlignment: CrossAxisAlignment.start,
        //       children: [
        //         Text('Employee Status Filters', style: Theme.of(context).textTheme.bodySmall),
        //         const SizedBox(height: 8),
        //         Consumer<EmployeeNewcomerTerminationAnalyticsProvider>(
        //           builder: (context, provider, _) {
        //             final selectedFilters = provider.analyticsEmployeeStatusFilters;
        //             return Wrap(
        //               spacing: 8,
        //               alignment: WrapAlignment.start,
        //               children: [
        //                 ...selectedFilters.keys.map((filter) {
        //                   return FilterChip(
        //                     label: Text(filter),
        //                     selected: selectedFilters[filter] ?? false,
        //                     selectedColor: Colors.teal.shade700.withAlpha(100),
        //                     onSelected: (value) {
        //                       context.read<EmployeeNewcomerTerminationAnalyticsProvider>().toggleAnalyticsEmployeeStatusFilter(filter, value);
        //                     },
        //                   );
        //                 }),
        //               ],
        //             );
        //           },
        //         ),
        //         const SizedBox(height: 6),
        //         Text(
        //           '*Leave unselected to include all statuses',
        //           style: Theme.of(context).textTheme.labelLarge,
        //         ),
        //         const SizedBox(height: 20),
        //       ],
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Consumer<EmployeeNewcomerTerminationAnalyticsProvider>(
        //       builder: (context, provider, _) {
        //         return Column(
        //           children: [
        //             CheckboxListTile(
        //               contentPadding: EdgeInsets.zero,
        //               dense: true,
        //               value: provider.analyticsIncludeNewcomers,
        //               title: Text(
        //                 'Include Newcomers',
        //                 style: Theme.of(context).textTheme.bodySmall,
        //               ),
        //               onChanged: (value) {
        //                 context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsIncludeNewcomers(value ?? false);
        //               },
        //             ),
        //             CheckboxListTile(
        //               contentPadding: EdgeInsets.zero,
        //               dense: true,
        //               value: provider.analyticsIncludeSeparations,
        //               title: Text(
        //                 'Include Separations (Resignations/Terminations)',
        //                 style: Theme.of(context).textTheme.bodySmall,
        //               ),
        //               onChanged: (value) {
        //                 context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsIncludeSeparations(value ?? false);
        //               },
        //             ),
        //             const SizedBox(height: 20),
        //           ],
        //         );
        //       },
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Selector<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>(
        //       selector: (_, p) => p.analyticsStatus,
        //       builder: (context, status, _) {
        //         return ElevatedButton.icon(
        //           onPressed: status == EmployeeAnalyticsStatus.loading ? null : _generateReport,
        //           icon: const Icon(Icons.analytics_outlined),
        //           label: Text(
        //             'Generate Report',
        //             style: Theme.of(context).textTheme.bodySmall?.copyWith(
        //               color: Colors.white,
        //               fontWeight: FontWeight.bold,
        //             ),
        //           ),
        //         );
        //       },
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     key: _resultsKey,
        //     child: Selector<EmployeeNewcomerTerminationAnalyticsProvider, bool>(
        //       selector: (_, p) => p.analyticsReportRequested,
        //       builder: (context, requested, _) {
        //         if (!requested) return const SizedBox.shrink();
        //         return const _AnalyticsResultsHeader();
        //       },
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Selector<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>(
        //       selector: (_, p) => p.analyticsStatus,
        //       builder: (context, status, _) {
        //         if (status == EmployeeAnalyticsStatus.loading) {
        //           return const Padding(
        //             padding: EdgeInsets.symmetric(vertical: 24),
        //             child: Center(child: CircularProgressIndicator()),
        //           );
        //         }
        //         return const SizedBox.shrink();
        //       },
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Selector<EmployeeNewcomerTerminationAnalyticsProvider, String?>(
        //       selector: (_, p) => p.analyticsErrorMessage,
        //       builder: (context, error, _) {
        //         if (error == null) return const SizedBox.shrink();
        //         return Padding(
        //           padding: const EdgeInsets.only(top: 12),
        //           child: Column(
        //             crossAxisAlignment: CrossAxisAlignment.start,
        //             children: [
        //               Text(error, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
        //               const SizedBox(height: 12),
        //               Align(
        //                 alignment: Alignment.centerLeft,
        //                 child: ElevatedButton(
        //                   onPressed: _generateReport,
        //                   child: const Text('Retry'),
        //                 ),
        //               ),
        //             ],
        //           ),
        //         );
        //       },
        //     ),
        //   ),
        //   SliverToBoxAdapter(
        //     child: Selector<EmployeeNewcomerTerminationAnalyticsProvider, Map<String, dynamic>?>(
        //       selector: (_, p) => p.analyticsReport,
        //       builder: (context, report, _) {
        //         final status = context.select<EmployeeNewcomerTerminationAnalyticsProvider, EmployeeAnalyticsStatus>((p) => p.analyticsStatus);
        //         if (status == EmployeeAnalyticsStatus.loading) return const SizedBox.shrink();
        //         if (context.select<EmployeeNewcomerTerminationAnalyticsProvider, String?>((p) => p.analyticsErrorMessage) != null) {
        //           return const SizedBox.shrink();
        //         }
        //         if (context.select<EmployeeNewcomerTerminationAnalyticsProvider, bool>((p) => p.analyticsReportRequested) && report == null) {
        //           return Padding(
        //             padding: const EdgeInsets.only(top: 12),
        //             child: Text('No report data', style: Theme.of(context).textTheme.labelLarge),
        //           );
        //         }
        //         if (report == null) return const SizedBox.shrink();
        //         return _AnalyticsReportBody(
        //           report: report,
        //           newcomersSearchController: _newcomersSearchController,
        //           separationsSearchController: _separationsSearchController,
        //           onNewcomersQueryChanged: (q) => context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsNewcomersSearchQuery(q),
        //           onSeparationsQueryChanged: (q) => context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsSeparationsSearchQuery(q),
        //         );
        //       },
        //     ),
        //   ),
        //   const SliverToBoxAdapter(child: SizedBox(height: 24)),
        // ],
      ),
    );
  }
}

class _AnalyticsOverviewCard extends StatelessWidget {
  const _AnalyticsOverviewCard();

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).brightness == Brightness.dark ? Colors.cyan.shade200 : Colors.cyan.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.teal.withAlpha(50),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 20, color: textColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Analytics Overview',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'View newcomers and separations (resignations/terminations) for a selected date range.'
            'Configure filters to narrow down the data as needed.',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}

class _DateRangeRow extends StatelessWidget {
  final TextEditingController startDateController;
  final TextEditingController endDateController;
  final Future<void> Function() onPickStartDate;
  final Future<void> Function() onPickEndDate;

  const _DateRangeRow({
    required this.startDateController,
    required this.endDateController,
    required this.onPickStartDate,
    required this.onPickEndDate,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: textFormField(
            context: context,
            isDense: true,
            label: 'Start Date',
            hint: 'Start date',
            controller: startDateController,
            isReadOnly: true,
            onTap: onPickStartDate,
            validator: TextFormFieldValidation.validate,
            suffix: const Icon(Icons.calendar_month_rounded),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: textFormField(
            context: context,
            isDense: true,
            label: 'End Date',
            hint: 'End date',
            controller: endDateController,
            isReadOnly: true,
            onTap: onPickEndDate,
            validator: TextFormFieldValidation.validate,
            suffix: const Icon(Icons.calendar_month_rounded),
          ),
        ),
      ],
    );
  }
}

class _CompanyLocationFilters extends StatelessWidget {
  final List<CompanyModel> allCompanies;
  final List<CompanyLocationModel> allLocations;
  final List<String> companyValues;
  final List<String> locationValues;
  final List<CompanyLocationModel> filteredLocations;
  final int? selectedCompanyId;
  final int? selectedLocationId;

  const _CompanyLocationFilters({
    required this.allCompanies,
    required this.allLocations,
    required this.companyValues,
    required this.locationValues,
    required this.filteredLocations,
    required this.selectedCompanyId,
    required this.selectedLocationId,
  });

  String? _companyNameById(List<CompanyModel> companies, int? id) {
    if (id == null) return null;
    final matches = companies.where((c) => c.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  String? _locationNameById(List<CompanyLocationModel> locations, int? id) {
    if (id == null) return null;
    final matches = locations.where((l) => l.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SearchFilterDropdown(
          label: 'Company',
          icon: Icons.apartment_rounded,
          defaultValue: 'All Companies',
          selectedValue: selectedCompanyId == null ? null : _companyNameById(allCompanies, selectedCompanyId),
          values: companyValues,
          onChanged: (value) {
            if (value == null || value == 'All Companies') {
              context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsCompanyId(null);
              return;
            }
            final matches = allCompanies.where((c) => c.name == value).toList();
            context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsCompanyId(matches.isEmpty ? null : matches.first.id);
          },
        ),
        const SizedBox(height: 16),
        SearchFilterDropdown(
          label: 'Location',
          icon: Icons.location_on_rounded,
          defaultValue: 'All Locations',
          enabled: selectedCompanyId != null,
          selectedValue: selectedLocationId == null ? null : _locationNameById(allLocations, selectedLocationId),
          values: locationValues,
          onChanged: (value) {
            if (selectedCompanyId == null) {
              context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsLocationId(null);
              return;
            }
            if (value == null || value == 'All Locations') {
              context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsLocationId(null);
              return;
            }
            final matches = filteredLocations.where((l) => l.name == value).toList();
            context.read<EmployeeNewcomerTerminationAnalyticsProvider>().setAnalyticsLocationId(matches.isEmpty ? null : matches.first.id);
          },
        ),
      ],
    );
  }
}

class _AnalyticsResultsHeader extends StatelessWidget {
  const _AnalyticsResultsHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Divider(height: 20),
        Row(
          children: [
            const Icon(Icons.insights_rounded),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Analytics Results',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnalyticsReportBody extends StatelessWidget {
  final Map<String, dynamic> report;
  final TextEditingController newcomersSearchController;
  final TextEditingController separationsSearchController;
  final ValueChanged<String> onNewcomersQueryChanged;
  final ValueChanged<String> onSeparationsQueryChanged;

  const _AnalyticsReportBody({
    required this.report,
    required this.newcomersSearchController,
    required this.separationsSearchController,
    required this.onNewcomersQueryChanged,
    required this.onSeparationsQueryChanged,
  });

  int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeNewcomerTerminationAnalyticsProvider>();

    final summary = report['summary'];
    final totalEmployees = _asInt(summary is Map ? summary['total_employees'] : null);
    final totalNewcomers = _asInt(summary is Map ? summary['total_newcomers'] : null);
    final totalSeparations = _asInt(summary is Map ? summary['total_separations'] : null);
    final netChange = totalNewcomers - totalSeparations;

    final newcomersEmployees = provider.analyticsNewcomersEmployees;
    final separationsEmployees = provider.analyticsSeparationsEmployees;

    final newcomersFiltered = provider.analyticsNewcomersFilteredEmployees;
    final separationsFiltered = provider.analyticsSeparationsFilteredEmployees;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  _SummaryCard(title: 'Newcomers', value: totalNewcomers.toString(), valueColor: Colors.green),
                  const SizedBox(height: 12),
                  _SummaryCard(title: 'Separations', value: totalSeparations.toString(), valueColor: Colors.orange),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  _SummaryCard(title: 'Total Employees', value: totalEmployees.toString(), valueColor: Colors.purple),
                  const SizedBox(height: 12),
                  _SummaryCard(
                    title: 'Net Change',
                    value: netChange.toString(),
                    valueColor: netChange >= 0 ? Colors.green : Colors.red,
                  ),
                ],
              ),
            ),
          ],
        ),

        if(newcomersEmployees.isNotEmpty)... [
          const SizedBox(height: 16),
          _EmployeesSection(
            title: 'Newcomers',
            leading: const Icon(Icons.person_add),
            employeesCount: newcomersEmployees.length,
            searchController: newcomersSearchController,
            onSearchChanged: onNewcomersQueryChanged,
            employees: newcomersEmployees,
            filteredEmployees: newcomersFiltered,
          ),

        ],

        if(separationsEmployees.isNotEmpty)... [
          const SizedBox(height: 8),
          _EmployeesSection(
            title: 'Separations',
            leading: const Icon(Icons.person_off_rounded),
            employeesCount: separationsEmployees.length,
            searchController: separationsSearchController,
            onSearchChanged: onSeparationsQueryChanged,
            employees: separationsEmployees,
            filteredEmployees: separationsFiltered,
          ),
        ],
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final Color? valueColor;

  const _SummaryCard({
    required this.title,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: valueColor,
                    ),
              ),
              const SizedBox(height: 6),
              Text(title, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmployeesSection extends StatelessWidget {
  final String title;
  final Widget leading;
  final int employeesCount;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<Map<String, dynamic>> employees;
  final List<Map<String, dynamic>> filteredEmployees;

  const _EmployeesSection({
    required this.title,
    required this.leading,
    required this.employeesCount,
    required this.searchController,
    required this.onSearchChanged,
    required this.employees,
    required this.filteredEmployees,
  });

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
      initiallyExpanded: true,
      leading: leading,
      title: Text('$title ($employeesCount)'),
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: searchController,
          builder: (context, value, _) {
            return textFormField(
              context: context,
              hint: 'Search ${title.toLowerCase()}...',
              controller: searchController,
              onChanged: (v) => onSearchChanged(v ?? ''),
              suffix: value.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(Icons.clear),
                    )
                  : null,
            );
          },
        ),
        const SizedBox(height: 12),
        if (employees.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('No ${title.toLowerCase()} found', style: Theme.of(context).textTheme.labelLarge),
          )
        else if (filteredEmployees.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('No match found', style: Theme.of(context).textTheme.labelLarge),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 400),
            child: Scrollbar(
              child: ListView.separated(
                itemCount: filteredEmployees.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) => _EmployeeTile(employee: filteredEmployees[index]),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  final Map<String, dynamic> employee;

  const _EmployeeTile({required this.employee});

  String? _safeString(dynamic v) {
    if (v == null) return null;
    if (v is String) return v;
    return v.toString();
  }

  @override
  Widget build(BuildContext context) {
    final name = _safeString(employee['name']) ?? '-';
    final employeeId = _safeString(employee['employee_id']);
    final designation = _safeString(employee['designation']);
    final department = _safeString(employee['department']);
    final company = _safeString(employee['company']);
    final location = _safeString(employee['location']);
    final status = _safeString(employee['employment_status']);

    final resignationReason = _safeString(employee['resignation_reason']);
    final terminationReason = _safeString(employee['termination_reason']);
    final terminationType = _safeString(employee['termination_type']);

    String? extraLine;
    if ((status ?? '').toLowerCase() == 'resigned' && resignationReason != null && resignationReason.isNotEmpty) {
      extraLine = 'Reason: $resignationReason';
    }
    if ((status ?? '').toLowerCase() == 'terminated') {
      final pieces = <String>[];
      if (terminationType != null && terminationType.isNotEmpty) pieces.add('Type: $terminationType');
      if (terminationReason != null && terminationReason.isNotEmpty) pieces.add('Reason: $terminationReason');
      if (pieces.isNotEmpty) extraLine = pieces.join(' • ');
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            if (employeeId != null && employeeId.isNotEmpty)
              Text('ID: $employeeId', style: Theme.of(context).textTheme.labelLarge),
            if ((designation != null && designation.isNotEmpty) || (department != null && department.isNotEmpty))
              Text(
                [designation, department].where((e) => e != null && e.isNotEmpty).join(' • '),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            if ((company != null && company.isNotEmpty) || (location != null && location.isNotEmpty))
              Text(
                [company, location].where((e) => e != null && e.isNotEmpty).join(' • '),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            const SizedBox(height: 6),
            Text(
              'Status: ${status ?? '-'}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: (status ?? '').toLowerCase() == 'resigned'
                        ? Colors.orange
                        : (status ?? '').toLowerCase() == 'terminated'
                            ? Colors.red
                            : null,
                  ),
            ),
            if (extraLine != null) ...[
              const SizedBox(height: 6),
              Text(extraLine, style: Theme.of(context).textTheme.labelLarge),
            ],
          ],
        ),
      ),
    );
  }
}
