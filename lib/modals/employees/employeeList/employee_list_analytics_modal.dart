import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/business_company_provider.dart';
import 'package:nexora/repositories/employee_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/form_validators.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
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
  DateTime? _selectedStartDate = DateTime.now();
  DateTime? _selectedEndDate = DateTime.now();

  TextEditingController startDateController = TextEditingController();
  TextEditingController endDateController = TextEditingController();

  final TextEditingController _newcomersSearchController = TextEditingController();
  final TextEditingController _separationsSearchController = TextEditingController();

  int? _selectedCompanyId;
  int? _selectedLocationId;

  final Map<String, bool> _selectedFilters = {
    'Active': false,
    'Inactive': false,
    'Terminated': false,
    'Resigned': false,
  };

  bool includeNewcomers = false;
  bool includeSeparations = false;

  bool _reportRequested = false;
  bool _isGeneratingReport = false;
  String? _reportError;
  Map<String, dynamic>? _report;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    startDateController.text = DateFormat('dd-MM-yyyy').format(_selectedStartDate!);
    endDateController.text = DateFormat('dd-MM-yyyy').format(_selectedEndDate!);
    super.initState();
  }

  @override
  void dispose() {
    startDateController.dispose();
    endDateController.dispose();
    _newcomersSearchController.dispose();
    _separationsSearchController.dispose();
    super.dispose();
  }

  List<String> _statusFilterForApi() {
    final selected = _selectedFilters.entries
        .where((e) => e.value == true)
        .map((e) => e.key.trim().toLowerCase())
        .toList();
    return selected;
  }

  String? _safeString(dynamic v) {
    if (v == null) return null;
    if (v is String) return v;
    return v.toString();
  }

  bool _matchesQuery(Map<String, dynamic> e, String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    final haystack = <String?>[
      _safeString(e['name']),
      _safeString(e['employee_id']),
      _safeString(e['department']),
      _safeString(e['designation']),
      _safeString(e['company']),
      _safeString(e['location']),
      _safeString(e['employment_status']),
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(q);
  }

  Future<void> _generateReport() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _reportRequested = true;
      _isGeneratingReport = true;
      _reportError = null;
      _report = null;
    });

    if (_selectedStartDate == null || _selectedEndDate == null) {
      setState(() {
        _isGeneratingReport = false;
        _reportError = 'Start Date and End Date are required';
      });
      return;
    }

    if (!includeNewcomers && !includeSeparations) {
      setState(() {
        _isGeneratingReport = false;
        _reportError = 'Select at least one: Include Newcomers or Include Separations';
      });
      return;
    }

    final startDate = DateFormat('yyyy-MM-dd').format(_selectedStartDate!);
    final endDate = DateFormat('yyyy-MM-dd').format(_selectedEndDate!);

    try {
      final repo = context.read<EmployeeRepository>();
      final result = await repo.fetchEmployeeNewcomerTerminationCount(
        startDate: startDate,
        endDate: endDate,
        companyId: _selectedCompanyId,
        locationId: _selectedLocationId,
        statusFilter: _statusFilterForApi(),
        includeNewcomers: includeNewcomers,
        includeSeparations: includeSeparations,
      );

      if (!mounted) return;
      setState(() {
        _report = result;
        _isGeneratingReport = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isGeneratingReport = false;
        _reportError = e.message ?? 'Failed to generate report';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isGeneratingReport = false;
        _reportError = 'Network error. Please check your connection and try again.';
      });
    }
  }

  int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  List<Map<String, dynamic>> _extractEmployees(dynamic section) {
    if (section is Map) {
      final employees = section['employees'];
      if (employees is List) {
        return employees
            .whereType<dynamic>()
            .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
            .toList();
      }
    }
    return <Map<String, dynamic>>[];
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    Color? valueColor,
  }) {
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
              Text(
                title,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmployeeTile(Map<String, dynamic> e) {
    final name = _safeString(e['name']) ?? '-';
    final employeeId = _safeString(e['employee_id']);
    final designation = _safeString(e['designation']);
    final department = _safeString(e['department']);
    final company = _safeString(e['company']);
    final location = _safeString(e['location']);
    final status = _safeString(e['employment_status']);

    final resignationReason = _safeString(e['resignation_reason']);
    final terminationReason = _safeString(e['termination_reason']);
    final terminationType = _safeString(e['termination_type']);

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
    final businessProvider = context.read<BusinessCompanyProvider>();
    final allCompanies = businessProvider.companies;
    final allLocations = businessProvider.locations;

    final companyValues = allCompanies
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final filteredLocations = _selectedCompanyId == null
        ? allLocations
        : allLocations.where((l) => l.companyId == _selectedCompanyId).toList();

    final locationValues = filteredLocations
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Container(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.analytics_rounded),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Employee Newcomer & Termination Analytics',
                )
              ),
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.close),
                tooltip: 'Close',
              )
            ],
          ),
          const Divider(height: 20,),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.teal.withAlpha(50),
              borderRadius: BorderRadius.circular(16)
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: Theme.of(context).brightness == Brightness.dark ?
                      Colors.cyan.shade200 : Colors.cyan.shade800,
                    ),
                    const SizedBox(width: 8,),
                    Flexible(
                      child: Text(
                        'Analytics Overview',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).brightness == Brightness.dark ?
                          Colors.cyan.shade200 : Colors.cyan.shade800,
                          fontWeight: FontWeight.bold
                        ),
                      ),
                    )
                  ],
                ),

                const SizedBox(height: 6,),

                Text(
                  "View newcomers and separations (resignations/terminations) for a selected date range."
                  "Configure filters to narrow down the data as needed.",
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).brightness == Brightness.dark ?
                    Colors.cyan.shade200 : Colors.cyan.shade800
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20,),

          Form(
            key: _formKey,
            child: Row(
              children: [
                Expanded(
                  child: textFormField(
                    context: context,
                    label: "Start Date",
                    hint: "Start date",
                    controller: startDateController,
                    isReadOnly: true,
                    onTap: () async {
                      _selectedStartDate = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2022),
                        lastDate: DateTime(2030),
                        initialDate: DateTime.now(),
                        helpText: "Start Date"
                      );
                      if (_selectedStartDate != null) {
                        startDateController.text = DateFormat('dd-MM-yyyy').format(_selectedStartDate!);
                      }
                    },
                    validator: TextFormFieldValidation.validate,
                    suffix: const Icon(Icons.calendar_month_rounded),
                  ),
                ),

                const SizedBox(width: 8,),

                Expanded(
                  child: textFormField(
                    context: context,
                    label: "End Date",
                    hint: "End date",
                    controller: endDateController,
                    isReadOnly: true,
                    onTap: () async {
                      _selectedEndDate = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2022),
                        lastDate: DateTime(2030),
                        initialDate: DateTime.now(),
                        helpText: "Start Date",
                      );
                      if (_selectedEndDate != null) {
                        endDateController.text = DateFormat('dd-MM-yyyy').format(_selectedEndDate!);
                      }
                    },
                    validator: TextFormFieldValidation.validate,
                    suffix: const Icon(Icons.calendar_month_rounded),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16,),

          SearchFilterDropdown(
            label: 'Company',
            icon: Icons.apartment_rounded,
            defaultValue: 'All Companies',
            isDense: false,
            selectedValue: _selectedCompanyId == null
                ? null
                : _companyNameById(allCompanies, _selectedCompanyId),
            values: companyValues,
            onChanged: (value) {
              setState(() {
                if (value == null || value == 'All Companies') {
                  _selectedCompanyId = null;
                  _selectedLocationId = null;
                  return;
                }
                final matches = allCompanies.where((c) => c.name == value).toList();
                _selectedCompanyId = matches.isEmpty ? null : matches.first.id;
                _selectedLocationId = null;
              });
            },
          ),

          const SizedBox(height: 16,),

          SearchFilterDropdown(
            label: 'Location',
            icon: Icons.location_on_rounded,
            defaultValue: 'All Locations',
            enabled: _selectedCompanyId != null,
            isDense: false,
            selectedValue: _selectedLocationId == null
                ? null
                : _locationNameById(allLocations, _selectedLocationId),
            values: locationValues,
            onChanged: (value) {
              setState(() {
                if (_selectedCompanyId == null) {
                  _selectedLocationId = null;
                  return;
                }
                if (value == null || value == 'All Locations') {
                  _selectedLocationId = null;
                  return;
                }
                final matches = filteredLocations.where((l) => l.name == value).toList();
                _selectedLocationId = matches.isEmpty ? null : matches.first.id;
              });
            },
          ),

          const SizedBox(height: 20,),

          Text(
            'Employee Status Filters',
            style: Theme.of(context).textTheme.bodySmall,
          ),

          const SizedBox(height: 8,),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.start,
            children: [
              ..._selectedFilters.keys.map((filter) {
                return FilterChip(
                  label: Text(filter),
                  selected: _selectedFilters[filter] ?? false,
                  selectedColor: Colors.teal.shade700.withAlpha(100),
                  onSelected: (value) {
                    setState(() {
                      _selectedFilters[filter] = value;
                    });
                  },
                );
              }),
            ],
          ),

          const SizedBox(height: 6,),

          Text(
            '*Leave unselected to include all statuses',
            style: Theme.of(context).textTheme.labelLarge,
          ),

          const SizedBox(height: 20,),

          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: includeNewcomers,
            title: Text(
              'Include Newcomers',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            onChanged: (value) {
              setState(() {
                includeNewcomers = value ?? false;
              });
            }
          ),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: includeSeparations,
              title: Text(
                'Include Separations (Resignations/Terminations)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              onChanged: (value) {
                setState(() {
                  includeSeparations = value ?? false;
                });
              }
          ),

          const SizedBox(height: 20,),

          ElevatedButton.icon(
            onPressed: _isGeneratingReport ? null : _generateReport,
            icon: const Icon(Icons.analytics_outlined),
            label: Text(
              'Generate Report',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold
              ),
            ),
          ),

          if (_reportRequested) ...[
            Column(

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
                const SizedBox(height: 12),
                if (_isGeneratingReport)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_reportError != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_reportError!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ElevatedButton(
                          onPressed: _generateReport,
                          child: const Text('Retry'),
                        ),
                      ),
                    ],
                  )
                else if (_report == null)
                  Text('No report data', style: Theme.of(context).textTheme.labelLarge)
                else ...[
                  Builder(
                    builder: (context) {
                      final summary = _report!['summary'];
                      final totalEmployees = _asInt(summary is Map ? summary['total_employees'] : null);
                      final totalNewcomers = _asInt(summary is Map ? summary['total_newcomers'] : null);
                      final totalSeparations = _asInt(summary is Map ? summary['total_separations'] : null);
                      final netChange = totalNewcomers - totalSeparations;

                      final newcomersEmployees = _extractEmployees(_report!['newcomers']);
                      final separationsEmployees = _extractEmployees(_report!['separations']);

                      final newcomersFiltered = newcomersEmployees
                          .where((e) => _matchesQuery(e, _newcomersSearchController.text.trim()))
                          .toList();
                      final separationsFiltered = separationsEmployees
                          .where((e) => _matchesQuery(e, _separationsSearchController.text.trim()))
                          .toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    _buildSummaryCard(title: 'Newcomers', value: totalNewcomers.toString(), valueColor: Colors.green),
                                    const SizedBox(height: 12),
                                    _buildSummaryCard(title: 'Separations', value: totalSeparations.toString(), valueColor: Colors.orange),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  children: [
                                    _buildSummaryCard(title: 'Total Employees', value: totalEmployees.toString(), valueColor: Colors.purple),
                                    const SizedBox(height: 12),
                                    _buildSummaryCard(
                                      title: 'Net Change',
                                      value: netChange.toString(),
                                      valueColor: netChange >= 0 ? Colors.green : Colors.red,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ExpansionTile(
                            initiallyExpanded: true,
                            leading: const Icon(Icons.person_add_alt_rounded),
                            title: Text('Newcomers (${newcomersEmployees.length})'),
                            children: [

                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: textFormField(
                                  context: context,
                                  hint: 'Search newcomers...',
                                  controller: _newcomersSearchController,
                                  onChanged: (_) => setState(() {}),
                                  suffix: _newcomersSearchController.text.isNotEmpty
                                    ? IconButton(
                                    onPressed: () => _newcomersSearchController.clear(),
                                    icon: const Icon(Icons.clear),
                                  ) : null,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (newcomersEmployees.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text('No newcomers found', style: Theme.of(context).textTheme.labelLarge),
                                )
                              else if (newcomersFiltered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text('No match found', style: Theme.of(context).textTheme.labelLarge),
                                )
                              else
                                SizedBox(
                                  height: 500,
                                  child: Scrollbar(
                                    child: ListView.builder(
                                      itemCount: newcomersFiltered.length,
                                      itemBuilder: (context, index) => _buildEmployeeTile(newcomersFiltered[index]),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ExpansionTile(
                            initiallyExpanded: true,
                            leading: const Icon(Icons.person_off_rounded),
                            title: Text('Separations (${separationsEmployees.length})'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: textFormField(
                                  context: context,
                                  hint: 'Search separations...',
                                  controller: _separationsSearchController,
                                  onChanged: (_) => setState(() {}),
                                  suffix: _separationsSearchController.text.isNotEmpty
                                    ? IconButton(
                                    onPressed: () => _separationsSearchController.clear(),
                                    icon: const Icon(Icons.clear),
                                  ) : null,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (separationsEmployees.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text('No separations found', style: Theme.of(context).textTheme.labelLarge),
                                )
                              else if (separationsFiltered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text('No match found', style: Theme.of(context).textTheme.labelLarge),
                                )
                              else
                                SizedBox(
                                  height: 500,
                                  child: Scrollbar(
                                    child: ListView.builder(
                                      itemCount: separationsFiltered.length,
                                      itemBuilder: (context, index) => _buildEmployeeTile(separationsFiltered[index]),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),

          ],

        ],
      ),
    );
  }
}
