import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/business_company_provider.dart';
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
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  TextEditingController startDateController = TextEditingController();
  TextEditingController endDateController = TextEditingController();

  int? _selectedCompanyId;
  int? _selectedLocationId;

  Map<String, bool> _selectedFilters = {
    'Active': false,
    'Inactive': false,
    'Terminated': false,
    'Resigned': false,
  };

  bool includeNewcomers = false;
  bool includeSeparations = false;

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

          Row(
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
                  suffix: const Icon(Icons.calendar_month_rounded),
                ),
              ),
            ],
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
            onPressed: () {
              // TODO: Generate Report
            },
            icon: const Icon(Icons.analytics_outlined),
            label: Text(
              'Generate Report',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold
              ),
            ),
          ),

        ],
      ),
    );
  }
}
