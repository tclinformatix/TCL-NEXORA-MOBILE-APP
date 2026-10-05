import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_operations_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/bullet_list_with_title.dart';
import 'package:nexora/widgets/general/numbered_list.dart';
import 'package:provider/provider.dart';

import '../../../models/company_model.dart';
import '../../../providers/businessCompanyProviders/business_company_provider.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';

class EmployeeBulkOperationsModalShell extends StatefulWidget {
  final IconData icon;
  final String title;
  final EmployeeBulkOperationsInstructions instructions;
  final String templateDownloadInstruction;
  final EmployeeBulkOperationsInstructions? excelRequirements;
  final String submitButtonLabel;
  final int uploadSizeLimit;
  final EmployeeBulkOperationType operationType;

  const EmployeeBulkOperationsModalShell({
    super.key,
    required this.icon,
    required this.title,
    required this.instructions,
    required this.templateDownloadInstruction,
    this.excelRequirements,
    required this.submitButtonLabel,
    required this.uploadSizeLimit,
    required this.operationType,
  });

  @override
  State<EmployeeBulkOperationsModalShell> createState() => _EmployeeBulkOperationsModalShellState();
}

class _EmployeeBulkOperationsModalShellState extends State<EmployeeBulkOperationsModalShell> {
  String? _companyNameById(List<CompanyModel> companies, int? id) {
    if (id == null) return null;
    final matches = companies.where((c) => c.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  Future<void> _downloadTemplate() async {
    final provider = context.read<EmployeeBulkOperationsProvider>();
    final result = await provider.downloadTemplate(widget.operationType);
    if (!mounted || result == null) return;
    CustomToast.showToast('Downloaded: ${result.fileName}', type: ToastType.success);
  }

  Future<void> _pickFile() async {
    final provider = context.read<EmployeeBulkOperationsProvider>();
    final file = await provider.pickFile(uploadSizeLimitMb: widget.uploadSizeLimit);
    if (!mounted) return;
    if (file == null) {
      final err = provider.errorMessage;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }
    CustomToast.showToast('Selected: ${file.name}', type: ToastType.success);
  }

  String _formatUploadResultMessage(Map<String, dynamic> res) {
    final msg = res['message'];
    if (msg is String && msg.isNotEmpty) return msg;

    if (res.containsKey('successful') || res.containsKey('failed')) {
      final successful = res['successful'];
      final failed = res['failed'];
      final totalRows = res['total_rows'];
      return 'Upload complete. Successful: $successful, Failed: $failed${totalRows != null ? ', Total: $totalRows' : ''}';
    }

    if (res.containsKey('total_employees_created') || res.containsKey('total_employees_updated')) {
      final created = res['total_employees_created'];
      final updated = res['total_employees_updated'];
      return 'Upload complete. Created: $created, Updated: $updated';
    }

    return 'Upload complete';
  }

  Future<void> _upload() async {
    final provider = context.read<EmployeeBulkOperationsProvider>();
    final res = await provider.uploadSelectedFile(widget.operationType);
    if (!mounted) return;

    if (res == null) {
      final err = provider.errorMessage;
      if (err != null && err.isNotEmpty) {
        CustomToast.showToast(err, type: ToastType.error);
      }
      return;
    }

    final errors = res['errors'];
    final hasErrors = errors is List && errors.isNotEmpty;
    final message = _formatUploadResultMessage(res);
    CustomToast.showToast(message, type: hasErrors ? ToastType.warning : ToastType.success);
    if (hasErrors) {
      final first = errors.first;
      if (first != null) {
        CustomToast.showToast(first.toString(), type: ToastType.warning);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessProvider = context.watch<BusinessCompanyProvider>();
    final allCompanies = businessProvider.companies;

    final selectedCompanyId = context.select<EmployeeBulkOperationsProvider, int?>((p) => p.companyId);
    final isCompanySelected = context.select<EmployeeBulkOperationsProvider, bool>((p) => p.isCompanySelected);
    final selectedFile = context.select<EmployeeBulkOperationsProvider, dynamic>((p) => p.selectedFile);
    final isDownloading = context.select<EmployeeBulkOperationsProvider, bool>((p) => p.isDownloading);
    final isUploading = context.select<EmployeeBulkOperationsProvider, bool>((p) => p.isUploading);

    final companyValues = allCompanies
        .map((e) => e.name)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          ModalHeaderSliverAppBar(
            icon: widget.icon,
            title: widget.title,
            onClose: () {
              context.read<EmployeeBulkOperationsProvider>().reset();
              Navigator.pop(context);
            },
          )
        ],
        body: ListView(
          children: [
            const SizedBox(height: 10),
            _InstructionsCard(
              instructions: widget.instructions,
              instructionsColor: Colors.teal,
            ),
            const SizedBox(height: 16),
            SearchableDropdown(
                label: "Select Company",
                defaultValue: "Choose a Company...",
                isDense: false,
                selectedValue: selectedCompanyId == null ? null : _companyNameById(allCompanies, selectedCompanyId),
                values: companyValues,
                onChanged: (value) {
                  if (value == null || value == 'Choose a Company...') {
                    context.read<EmployeeBulkOperationsProvider>().setCompanyId(null);
                    return;
                  }
                  final matches = allCompanies.where((c) => c.name == value).toList();
                  context.read<EmployeeBulkOperationsProvider>().setCompanyId(matches.isEmpty ? null : matches.first.id);
                }
            ),
            const SizedBox(height: 16),
            _DownloadTemplateSection(
              isCompanySelected: isCompanySelected,
              instruction: widget.templateDownloadInstruction,
              onDownload: isDownloading ? null : _downloadTemplate,
            ),
            const SizedBox(height: 16),
            _UploadFileSection(
              isCompanySelected: isCompanySelected,
              uploadSizeLimit: widget.uploadSizeLimit,
              fileName: selectedFile?.name,
              onChooseFile: isUploading ? null : _pickFile,
              onFileRemove: isUploading ? null : () => context.read<EmployeeBulkOperationsProvider>().clearSelectedFile(),
            ),

            if(widget.excelRequirements != null)...[
              const SizedBox(height: 16),
              _ExcelFormatRequirementsCard(
                requirements: widget.excelRequirements!,
                requirementsColor: Colors.brown,
              ),
            ],

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 12,
                runSpacing: 12,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      context.read<EmployeeBulkOperationsProvider>().reset();
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.secondaryColor,
                      overlayColor: AppTheme.secondaryColorActive,
                    ),
                    child: const Text("Cancel"),
                  ),
                  ElevatedButton.icon(
                    onPressed: (!isCompanySelected || selectedFile == null || isUploading) ? null : _upload,
                    icon: const Icon(Icons.file_upload_outlined),
                    label: Text(widget.submitButtonLabel),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        overlayColor: AppTheme.primaryColorActive
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

          ],
        ),
      ),
    );
  }
}

// class _ModalHeader extends StatelessWidget {
//   final IconData icon;
//   final String title;
//
//   const _ModalHeader({required this.icon, required this.title});
//
//   @override
//   Widget build(BuildContext context) {
//     return SliverAppBar(
//       pinned: true,
//       leadingWidth: 20,
//       actionsPadding: const EdgeInsets.all(0),
//       shape: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
//       leading: Icon(icon),
//       title: Text(title, maxLines: 2,),
//       titleTextStyle: Theme.of(context).textTheme.bodyMedium,
//       backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
//       actions: [
//         IconButton(
//           onPressed: () {
//             context.read<EmployeeBulkOperationsProvider>().reset();
//             Navigator.pop(context);
//           },
//           icon: const Icon(Icons.close),
//           tooltip: 'Close',
//         ),
//       ],
//     );
//   }
// }

class _InstructionsCard extends StatelessWidget {
  final EmployeeBulkOperationsInstructions instructions;
  final MaterialColor instructionsColor;

  const _InstructionsCard({required this.instructions, required this.instructionsColor});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 20, color: textColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  instructions.title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          NumberedList(items: instructions.items, color: textColor, indent: 12),
        ],
      ),
    );
  }
}

class _DownloadTemplateSection extends StatelessWidget {
  final bool isCompanySelected;
  final String instruction;
  final void Function()? onDownload;

  const _DownloadTemplateSection({required this.isCompanySelected, required this.instruction, required this.onDownload});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Step 1: Download Template",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.withAlpha(30),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                instruction,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: !isCompanySelected ? null : onDownload,
                icon: const Icon(Icons.file_download_outlined),
                label: const Text("Download Template"),
              ),
            ],
          ),
        ),
      ]
    );
  }
}

class _UploadFileSection extends StatelessWidget {
  final bool isCompanySelected;
  final int uploadSizeLimit;
  final String? fileName;
  final VoidCallback? onChooseFile;
  final VoidCallback? onFileRemove;

  const _UploadFileSection({
    required this.isCompanySelected,
    required this.uploadSizeLimit,
    required this.fileName,
    required this.onChooseFile,
    required this.onFileRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Step 2: Upload Completed File",
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 6),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey.withAlpha(40),
            borderRadius: BorderRadius.circular(16),
          ),
          child: fileName == null
              ? _NoFileSelectedSection(isCompanySelected: isCompanySelected, onChooseFile: onChooseFile)
              : _FileSelectedSection(fileName: fileName!, onFileRemove: onFileRemove ?? () {}),
        ),

        const SizedBox(height: 8),
        if(!isCompanySelected)...[
          Text(
            "Please select a company first to enable file upload",
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.red,
            ),
          )
        ]
        else...[
          Text(
            "Supported formats: .xlsx, .xls (Max size: ${uploadSizeLimit}MB)",
            style: Theme.of(context).textTheme.labelLarge,
          )
        ],
      ],
    );
  }
}

class _NoFileSelectedSection extends StatelessWidget {
  final bool isCompanySelected;
  final VoidCallback? onChooseFile;

  const _NoFileSelectedSection({required this.isCompanySelected, required this.onChooseFile});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.file_present_outlined,
          size: 70,
          color: Colors.grey.withAlpha(120),
        ),
        const SizedBox(height: 8),
        const Text(
          "No file chosen",
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: !isCompanySelected ? null : onChooseFile,
          child: const Text("Choose File"),
        ),
      ],
    );
  }
}

class _FileSelectedSection extends StatelessWidget {
  final String fileName;
  final void Function()? onFileRemove;

  const _FileSelectedSection({required this.fileName, required this.onFileRemove});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.insert_drive_file_rounded,
          size: 40,
          color: Colors.green.shade700.withAlpha(120),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            fileName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        IconButton(
          onPressed: onFileRemove,
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
}

class _ExcelFormatRequirementsCard extends StatelessWidget {
  final EmployeeBulkOperationsInstructions requirements;
  final MaterialColor requirementsColor;

  const _ExcelFormatRequirementsCard({required this.requirements, required this.requirementsColor});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).brightness == Brightness.dark ? requirementsColor.shade200 : requirementsColor.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: requirementsColor.withAlpha(50),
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
                  requirements.title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          BulletListWithTitle(
            items: requirements.items,
            color: textColor,
            indent: 16,
          ),
        ],
      ),
    );
  }
}

class EmployeeBulkOperationsInstructions {
  final String title;
  final List<String> items;

  EmployeeBulkOperationsInstructions({required this.title, required this.items});
}
