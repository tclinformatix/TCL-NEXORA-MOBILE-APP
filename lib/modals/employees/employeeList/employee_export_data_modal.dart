
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_export_data_provider.dart';
import 'package:nexora/models/company_department_model.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../../models/company_location_model.dart';
import '../../../models/company_model.dart';
import '../../../providers/businessCompanyProviders/business_company_provider.dart';
import '../../../providers/employeeProviders/employee_provider.dart';
import '../../../widgets/filters/search_filter_dropdown.dart';

class EmployeeExportDataModal extends StatefulWidget {
  const EmployeeExportDataModal({super.key});

  @override
  State<EmployeeExportDataModal> createState() => _EmployeeExportDataModalState();
}

class _EmployeeExportDataModalState extends State<EmployeeExportDataModal> {

  final GlobalKey _previewKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  final TextEditingController _hireDateFromController = TextEditingController();
  final TextEditingController _hireDateToController = TextEditingController();

  final TextEditingController _searchTermController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = context.read<EmployeeExportDataProvider>();

    _hireDateFromController.text = provider.exportDataHireDateFromDisplay ?? '';
    _hireDateToController.text = provider.exportDataHireDateToDisplay ?? '';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      provider.loadExportFormats();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _hireDateFromController.dispose();
    _hireDateToController.dispose();
    _searchTermController.dispose();
    super.dispose();
  }

  Future<void> _preview() async {
    final ok = await context.read<EmployeeExportDataProvider>().loadExportPreview();
    if (!mounted) return;
    if (!ok) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _previewKey.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    });
  }

  Future<void> _exportCsv() async {
    final file = await context.read<EmployeeExportDataProvider>().exportCsv();
    if (!mounted || file == null) return;
    log('Saved: ${file.fileName}\n${file.savedPath ?? ''}');
    CustomToast.showToast('Exported: ${file.fileName}', type: ToastType.success);
  }

  Future<void> _exportExcel() async {
    final file = await context.read<EmployeeExportDataProvider>().exportExcel();
    if (!mounted || file == null) return;
    log('Saved: ${file.fileName}\n${file.savedPath ?? ''}');
    CustomToast.showToast('Exported: ${file.fileName}', type: ToastType.success);
  }

  Future<void> _exportPdf() async {
    final file = await context.read<EmployeeExportDataProvider>().exportPdf();
    if (!mounted || file == null) return;
    log('Saved: ${file.fileName}\n${file.savedPath ?? ''}');
    CustomToast.showToast('Exported: ${file.fileName}', type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final businessProvider = context.watch<BusinessCompanyProvider>();
    final allCompanies = businessProvider.companies;
    final allLocations = businessProvider.locations;
    final allDepartments = businessProvider.departments;

    final exportDataCompanyId = context.select<EmployeeExportDataProvider, int?>((p) => p.exportDataCompanyId);
    final exportDataLocationId = context.select<EmployeeExportDataProvider, int?>((p) => p.exportDataLocationId);
    final exportDataDepartmentId = context.select<EmployeeExportDataProvider, int?>((p) => p.exportDataDepartmentId);
    final exportDataEmployeeStatus = context.select<EmployeeExportDataProvider, String?>((p) => p.exportDataEmployeeStatus);

    final companyValues = allCompanies
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final filteredLocations = exportDataCompanyId == null
        ? allLocations
        : allLocations.where((l) => l.companyId == exportDataCompanyId).toList();

    final locationValues = filteredLocations
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final filteredDepartments = allDepartments.where((d) {
      if (exportDataCompanyId != null && d.companyId != exportDataCompanyId) return false;
      if (exportDataLocationId != null && d.locationId != exportDataLocationId) return false;
      return true;
    }).toList();

    final departmentValues = filteredDepartments
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          const SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ModalHeader(),
                Divider(height: 20),
                _ExportInstructionsCard(),
                SizedBox(height: 20),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CompanyLocationDepartmentStatusFilters(
                  allCompanies: allCompanies,
                  allLocations: allLocations,
                  allDepartments: allDepartments,
                  companyValues: companyValues,
                  locationValues: locationValues,
                  departmentValues: departmentValues,
                  filteredLocations: filteredLocations,
                  filteredDepartments: filteredDepartments,
                  selectedCompanyId: exportDataCompanyId,
                  selectedLocationId: exportDataLocationId,
                  selectedDepartmentId: exportDataDepartmentId,
                  selectedStatus: exportDataEmployeeStatus,
                ),

                const SizedBox(height: 12),

                _HireDateRangeRow(
                  hireDateFromController: _hireDateFromController,
                  hireDateToController: _hireDateToController,
                  onPickHireDateFrom: () async {
                    final provider = context.read<EmployeeExportDataProvider>();
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime(2022),
                      lastDate: DateTime.now(),
                      // initialDate: DateTime.now(),
                      helpText: 'Hire Date From',
                    );
                    if (picked == null) return;
                    if (!mounted) return;
                    provider.setExportDataHireDateFrom(picked);
                    _hireDateFromController.text = DateFormat('dd-MM-yyyy').format(picked);
                  },
                  onPickHireDateTo: () async {
                    final provider = context.read<EmployeeExportDataProvider>();
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime(2022),
                      lastDate: DateTime.now(),
                      // initialDate: DateTime.now(),
                      helpText: 'Hire Date To',
                    );
                    if (picked == null) return;
                    if (!mounted) return;
                    provider.setExportDataHireDateTo(picked);
                    _hireDateToController.text = DateFormat('dd-MM-yyyy').format(picked);
                  },
                ),

                const SizedBox(height: 16),

                textFormField(
                  context: context,
                  controller: _searchTermController,
                  label:"Search Term",
                  hint: "Search by ID, name, email...",
                  isDense: true,
                  onChanged: (value) {
                    context.read<EmployeeExportDataProvider>().setExportDataSearchQuery(value);
                  },
                ),

                const SizedBox(height: 16),

                Consumer<EmployeeExportDataProvider>(
                  builder: (context, provider, _) {
                    return Column(
                      children: [
                        SearchFilterDropdown(
                          label: 'PDF Layout',
                          icon: Icons.picture_as_pdf_outlined,
                          defaultValue: 'Portrait',
                          selectedValue: provider.selectedPdfLayout?.capitalize(),
                          values: const ['Landscape', 'Portrait'],
                          onChanged: (value) {
                            if (value == null) {
                              context.read<EmployeeExportDataProvider>().setExportPdfLayout('Portrait');
                              return;
                            }
                            context.read<EmployeeExportDataProvider>().setExportPdfLayout(value);
                          },
                        ),

                        const SizedBox(height: 16),

                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: provider.exportDataIncludeDetailedInformation ?? false,
                          title: Text(
                            'Include detailed information (personal, contact, education, etc.)',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onChanged: (v) {
                            context.read<EmployeeExportDataProvider>()
                                .setExportDataIncludeDetailedInformation(v == false ? null : v);
                          },
                        ),
                        // SwitchListTile(
                        //   contentPadding: EdgeInsets.zero,
                        //   value: provider.exportDataIncludeDetailedInformation,
                        //   title: const Text('Include detailed information'),
                        //   onChanged: (v) => context.read<EmployeeExportDataProvider>().setExportDataIncludeDetailedInformation(v),
                        // ),

                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),

                _ExportPreviewSection(
                  previewKey: _previewKey,
                  preview: _preview,
                ),

                const SizedBox(height: 16),

                _ExportFormatsSection(
                  onExportCsv: _exportCsv,
                  onExportExcel: _exportExcel,
                  onExportPdf: _exportPdf,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModalHeader extends StatelessWidget {
  const _ModalHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Icon(Icons.upload_file_outlined),
        const SizedBox(width: 12),
        const Expanded(
          child: Text('Export Employee Data'),
        ),
        const SizedBox(width: 4),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () {
            context.read<EmployeeExportDataProvider>().resetExportDataState();
            Navigator.pop(context);
          },
          icon: const Icon(Icons.close),
          tooltip: 'Close',
        )
      ],
    );
  }
}

class _ExportInstructionsCard extends StatelessWidget {
  const _ExportInstructionsCard();

  static const List<String> exportInstructions = [
    "Select a company (required)",
    "Apply optional filters to narrow down data",
    "Preview data before export",
    "Choose your preferred export format"
  ];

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
                  'Export Instructions',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _BulletList(items: exportInstructions, color: textColor),
        ],
      ),
    );
  }
}

class _BulletList extends StatelessWidget {
  final List<String> items;
  final Color? color;

  const _BulletList({required this.items, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items.map((e) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.circle, size: 8, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(e, style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
            ))),
          ],
        ),
      )).toList()
    );
  }
}

class _CompanyLocationDepartmentStatusFilters extends StatelessWidget {
  final List<CompanyModel> allCompanies;
  final List<CompanyLocationModel> allLocations;
  final List<CompanyDepartmentModel> allDepartments;
  final List<String> companyValues;
  final List<String> locationValues;
  final List<String> departmentValues;
  final List<CompanyLocationModel> filteredLocations;
  final List<CompanyDepartmentModel> filteredDepartments;
  final int? selectedCompanyId;
  final int? selectedLocationId;
  final int? selectedDepartmentId;
  final String? selectedStatus;

  const _CompanyLocationDepartmentStatusFilters({
    required this.allCompanies,
    required this.allLocations,
    required this.allDepartments,
    required this.companyValues,
    required this.locationValues,
    required this.departmentValues,
    required this.filteredLocations,
    required this.filteredDepartments,
    required this.selectedCompanyId,
    required this.selectedLocationId,
    required this.selectedDepartmentId,
    this.selectedStatus,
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

  String? _departmentNameById(List<CompanyDepartmentModel> departments, int? id) {
    if (id == null) return null;
    final matches = departments.where((d) => d.id == id).toList();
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
              context.read<EmployeeExportDataProvider>().setExportDataCompanyId(null);
              return;
            }
            final matches = allCompanies.where((c) => c.name == value).toList();
            context.read<EmployeeExportDataProvider>().setExportDataCompanyId(matches.isEmpty ? null : matches.first.id);
          },
        ),

        const SizedBox(height: 10),

        SearchFilterDropdown(
          label: 'Location',
          icon: Icons.location_on_rounded,
          defaultValue: 'All Locations',
          enabled: selectedCompanyId != null,
          selectedValue: selectedLocationId == null ? null : _locationNameById(allLocations, selectedLocationId),
          values: locationValues,
          onChanged: (value) {
            if (selectedCompanyId == null) {
              context.read<EmployeeExportDataProvider>().setExportDataLocationId(null);
              return;
            }
            if (value == null || value == 'All Locations') {
              context.read<EmployeeExportDataProvider>().setExportDataLocationId(null);
              return;
            }
            final matches = filteredLocations.where((l) => l.name == value).toList();
            context.read<EmployeeExportDataProvider>().setExportDataLocationId(matches.isEmpty ? null : matches.first.id);
          },
        ),

        const SizedBox(height: 10),

        SearchFilterDropdown(
          label: 'Department',
          icon: Icons.account_tree_rounded,
          defaultValue: 'All Departments',
          enabled: selectedCompanyId != null,
          selectedValue: selectedDepartmentId == null ? null : _departmentNameById(allDepartments, selectedDepartmentId),
          values: departmentValues,
          onChanged: (value) {
            if (selectedCompanyId == null || value == null || value == 'All Departments') {
              context.read<EmployeeExportDataProvider>().setExportDataDepartmentId(null);
              return;
            }
            final matches = filteredDepartments.where((d) => d.name == value).toList();
            context.read<EmployeeExportDataProvider>().setExportDataDepartmentId(matches.isEmpty ? null : matches.first.id);
          },
        ),

        const SizedBox(height: 10),

        SearchFilterDropdown(
          label: 'Status',
          icon: Icons.tune_rounded,
          defaultValue: 'Status',
          selectedValue: selectedStatus,
          values: context.select<EmployeeProvider, List<String>>((p) => p.employeeStatuses),
          onChanged: (value) {
            if (value == null || value == 'Status') {
              context.read<EmployeeExportDataProvider>().setExportDataEmployeeStatus(null);
              return;
            }
            context.read<EmployeeExportDataProvider>().setExportDataEmployeeStatus(value);
          },
        ),
      ],
    );
  }
}

class _HireDateRangeRow extends StatelessWidget {
  final TextEditingController hireDateFromController;
  final TextEditingController hireDateToController;
  final Future<void> Function() onPickHireDateFrom;
  final Future<void> Function() onPickHireDateTo;

  const _HireDateRangeRow({
    required this.hireDateFromController,
    required this.hireDateToController,
    required this.onPickHireDateFrom,
    required this.onPickHireDateTo,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: textFormField(
            context: context,
            isDense: true,
            label: 'Hire Date From',
            hint: 'Hire Date From',
            controller: hireDateFromController,
            isReadOnly: true,
            onTap: onPickHireDateFrom,
            suffix: const Icon(Icons.calendar_month_rounded),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: textFormField(
            context: context,
            isDense: true,
            label: 'Hire Date To',
            hint: 'Hire Date To',
            controller: hireDateToController,
            isReadOnly: true,
            onTap: onPickHireDateTo,
            suffix: const Icon(Icons.calendar_month_rounded),
          ),
        ),
      ],
    );
  }
}

class _ExportPreviewSection extends StatelessWidget {
  final GlobalKey previewKey;
  final void Function()? preview;

  const _ExportPreviewSection({required this.previewKey, required this.preview});

  @override
  Widget build(BuildContext context) {
    final requested = context.select<EmployeeExportDataProvider, bool>((p) => p.exportDataPreviewRequested);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.withAlpha(40),
        borderRadius: BorderRadiusGeometry.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.preview_rounded),
              const SizedBox(width: 8),
              Expanded(child: Text('Data Preview', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold))),
              const SizedBox(width: 4),
              Selector<EmployeeExportDataProvider, bool>(
                selector: (_, p) => p.isCompanySelected,
                builder: (context, hasCompany, _) {
                  return OutlinedButton.icon(
                    onPressed: hasCompany ? preview : null,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Preview'),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Selector<EmployeeExportDataProvider, EmployeeExportDataStatus>(
            key: previewKey,
            selector: (_, p) => p.exportPreviewStatus,
            builder: (context, status, _) {
              if (status == EmployeeExportDataStatus.initial) {
                return const _PreviewInitial();
              }
              if(requested) {
                if (status == EmployeeExportDataStatus.loading) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final error = context.select<EmployeeExportDataProvider, String?>((p) => p.exportDataErrorMessage);
                if (status == EmployeeExportDataStatus.error && error != null) {
                  return _PreviewError(error: error);
                }

                final preview = context.select<EmployeeExportDataProvider, Map<String, dynamic>?>((p) => p.exportPreview);
                if (preview == null || (preview['fields'] is List && preview['fields'].isEmpty)) {
                  return const _PreviewEmpty();
                }

                return _PreviewTable(preview: preview);
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }
}

class _PreviewKpiTile extends StatelessWidget {
  final String title;
  final Color? titleColor;
  final String value;
  final Color? valueColor;

  const _PreviewKpiTile({required this.title, required this.value, this.valueColor, this.titleColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(
          color: Theme.of(context).dividerColor,
        )
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: titleColor,
            )
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.bold
            )
          ),

        ],
      ),
    );
  }
}

class _PreviewInitial extends StatelessWidget {
  const _PreviewInitial();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      width: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.table_chart_outlined),
          const SizedBox(height: 8),
          Text(
            'Click "Preview Data" to see export summary',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            )
          ),
        ],
      )
    );
  }
}

class _PreviewError extends StatelessWidget {
  final String error;

  const _PreviewError({required this.error});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
        height: 200,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.table_chart),
            const SizedBox(height: 8),
            Text(
                'Error: $error',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold
                )
            ),
          ],
        )
    );
  }
}

class _PreviewEmpty extends StatelessWidget {
  const _PreviewEmpty();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
        height: 200,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.table_chart_outlined),
            const SizedBox(height: 8),
            Text(
              'No preview data',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold
              ),
            ),
          ],
        )
    );
  }
}

class _PreviewTable extends StatelessWidget {
  final Map<String, dynamic> preview;

  const _PreviewTable({required this.preview});

  List<String> _fields() {
    final f = preview['fields'];
    if (f is List) {
      return f.whereType<dynamic>().map((e) => e.toString()).toList();
    }
    return const <String>[];
  }

  List<Map<String, dynamic>> _sampleData() {
    final s = preview['sample_data'];
    if (s is List) {
      return s
          .whereType<dynamic>()
          .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
          .toList();
    }
    return const <Map<String, dynamic>>[];
  }



  @override
  Widget build(BuildContext context) {
    ScrollController tableScrollController = ScrollController();

    final fields = _fields();
    final rows = _sampleData();
    final totalRecords = preview['total_records_found'];
    final previewRecords = preview['preview_records'];
    final numberOfFields = preview['fields'] is List ? preview['fields'].length : 0;
    bool isDetailed = context.select<EmployeeExportDataProvider, bool>((p) => p.exportDataIncludeDetailedInformation ?? false);
    final exportType = isDetailed ? 'Detailed' : 'Basic';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _PreviewKpiTile(
                title: 'Total Records',
                value: totalRecords.toString(),
                titleColor: AppTheme.primaryColor,
                valueColor: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PreviewKpiTile(
                title: 'Preview Records',
                value: previewRecords.toString(),
                valueColor: Theme.of(context).brightness == Brightness.dark ? Colors.cyan.shade300 : Colors.cyan.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PreviewKpiTile(
                title: 'Number of Fields',
                value: numberOfFields.toString(),
                valueColor: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade300 : Colors.orange.shade700,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PreviewKpiTile(
                title: 'Export Type',
                value: exportType,
                valueColor: Theme.of(context).brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Preview',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        if (fields.isEmpty || rows.isEmpty)
          Text('No sample data', style: Theme.of(context).textTheme.labelLarge)
        else
          RawScrollbar(
            padding: EdgeInsets.zero,
            controller: tableScrollController,
            interactive: true,
            thumbVisibility: true,
            radius: const Radius.circular(16),
            child: SingleChildScrollView(
              controller: tableScrollController,
              padding: const EdgeInsets.only(bottom: 8),
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingTextStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                dataTextStyle: Theme.of(context).textTheme.labelLarge,
                columnSpacing: 16,
                border: TableBorder.all(color: Theme.of(context).dividerColor),
                columns: fields.map((f) => DataColumn(label: Text(f))).toList(),
                rows: rows.map((r) {
                  return DataRow(
                    cells: fields.map((f) {
                      final v = r[f];
                      return DataCell(Text(v == null ? '' : v.toString()));
                    }).toList(),
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }
}

class _ExportFormatsSection extends StatelessWidget {
  final VoidCallback onExportCsv;
  final VoidCallback onExportExcel;
  final VoidCallback onExportPdf;

  const _ExportFormatsSection({
    required this.onExportCsv,
    required this.onExportExcel,
    required this.onExportPdf,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.file_present_outlined),
            const SizedBox(width: 8),
            Text('Choose Export Format', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 10),
        Selector<EmployeeExportDataProvider, EmployeeExportDataStatus>(
          selector: (_, p) => p.exportFormatsStatus,
          builder: (context, status, _) {
            if (status == EmployeeExportDataStatus.loading) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final provider = context.watch<EmployeeExportDataProvider>();
            final hasCompany = provider.isCompanySelected;
            final isExporting = provider.exportFileStatus == EmployeeExportDataStatus.loading;

            return Column(
              children: [
                _FormatTile(
                  icon: Icons.dataset_outlined,
                  title: 'CSV',
                  subtitle: 'Comma-separated values',
                  available: provider.isCsvAvailable,
                  requirements: _requirements(provider.exportFormats, 'csv'),
                  buttonLabel: 'Export CSV',
                  onPressed: (!hasCompany || isExporting || !provider.isCsvAvailable) ? null : onExportCsv,
                ),
                const SizedBox(height: 10),
                _FormatTile(
                  icon: Icons.table_rows_rounded,
                  title: 'Excel',
                  subtitle: 'Microsoft Excel (.xlsx)',
                  available: provider.isExcelAvailable,
                  requirements: _requirements(provider.exportFormats, 'excel'),
                  buttonLabel: 'Export Excel',
                  onPressed: (!hasCompany || isExporting || !provider.isExcelAvailable) ? null : onExportExcel,
                ),
                const SizedBox(height: 10),
                _FormatTile(
                  icon: Icons.picture_as_pdf_rounded,
                  title: 'PDF',
                  subtitle: 'Printable report',
                  available: provider.isPdfAvailable,
                  requirements: _requirements(provider.exportFormats, 'pdf'),
                  buttonLabel: 'Export PDF',
                  onPressed: (!hasCompany || isExporting || !provider.isPdfAvailable) ? null : onExportPdf,
                ),
                if (!hasCompany) ...[
                  const SizedBox(height: 8),
                  Text('Select a company to enable exports.', style: Theme.of(context).textTheme.labelLarge),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  String? _requirements(Map<String, dynamic>? formats, String key) {
    if (formats == null) return null;
    final section = formats[key];
    if (section is Map && section['requirements'] != null) {
      return section['requirements'].toString();
    }
    return null;
  }
}

class _FormatTile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String subtitle;
  final bool available;
  final String? requirements;
  final String buttonLabel;
  final VoidCallback? onPressed;

  const _FormatTile({
    this.icon,
    required this.title,
    required this.subtitle,
    required this.available,
    required this.requirements,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 24),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
                    ],
                  ),
                ),
                Text(
                  available ? 'Available' : 'Unavailable',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: available ? Colors.green : Colors.red),
                ),
              ],
            ),
            if (!available && requirements != null) ...[
              const SizedBox(height: 8),
              Text('Requires: $requirements', style: Theme.of(context).textTheme.labelLarge),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: onPressed,
                child: Text(buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
