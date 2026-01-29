import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/bullet_list_with_title.dart';
import 'package:nexora/widgets/general/numbered_list.dart';

class EmployeeBulkOperationsModalShell extends StatefulWidget {
  final IconData icon;
  final String title;
  final EmployeeBulkOperationsInstructions instructions;
  final String templateDownloadInstruction;
  final EmployeeBulkOperationsInstructions? excelRequirements;
  final String submitButtonLabel;
  final int uploadSizeLimit;

  const EmployeeBulkOperationsModalShell({
    super.key,
    required this.icon,
    required this.title,
    required this.instructions,
    required this.templateDownloadInstruction,
    this.excelRequirements,
    required this.submitButtonLabel,
    required this.uploadSizeLimit,
  });

  @override
  State<EmployeeBulkOperationsModalShell> createState() => _EmployeeBulkOperationsModalShellState();
}

class _EmployeeBulkOperationsModalShellState extends State<EmployeeBulkOperationsModalShell> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ModalHeader(icon: widget.icon, title: widget.title),
                const Divider(height: 20),
                _InstructionsCard(
                  instructions: widget.instructions,
                  instructionsColor: Colors.teal,
                ),
                const SizedBox(height: 20),
                SearchFilterDropdown(
                    label: "Select Company",
                    defaultValue: "Choose a Company...",
                    isDense: false,
                    onChanged: (value) {

                    }
                ),
                const SizedBox(height: 20),
                _DownloadTemplateSection(
                  instruction: widget.templateDownloadInstruction,
                  onDownload: () {

                  },
                ),
                const SizedBox(height: 20),
                _UploadFileSection(isCompanySelected: false, uploadSizeLimit: widget.uploadSizeLimit,),

                if(widget.excelRequirements != null)...[
                  const SizedBox(height: 20),
                  _ExcelFormatRequirementsCard(
                    requirements: widget.excelRequirements!,
                    requirementsColor: Colors.brown,
                  ),
                ],

                const SizedBox(height: 20),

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
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.secondaryColor,
                          overlayColor: AppTheme.secondaryColorActive,
                        ),
                        child: const Text("Cancel"),
                      ),
                      ElevatedButton.icon(
                        onPressed: () {},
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

              ],
            ),
          )
        ],
      ),
    );
  }
}

class _ModalHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _ModalHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title),
        ),
        const SizedBox(width: 4),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () {
            // context.read<EmployeeExportDataProvider>().resetExportDataState();
            Navigator.pop(context);
          },
          icon: const Icon(Icons.close),
          tooltip: 'Close',
        )
      ],
    );
  }
}

class _InstructionsCard extends StatelessWidget {
  final EmployeeBulkOperationsInstructions instructions;
  final MaterialColor instructionsColor;

  const _InstructionsCard({required this.instructions, required this.instructionsColor});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: instructionsColor.withAlpha(50),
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
          NumberedList(items: instructions.items, color: textColor),
        ],
      ),
    );
  }
}

class _DownloadTemplateSection extends StatelessWidget {
  final String instruction;
  final void Function()? onDownload;

  const _DownloadTemplateSection({required this.instruction, required this.onDownload});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withAlpha(30),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Step 1: Download Template",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            instruction,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onDownload,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text("Download Template"),
          ),
        ]
      ),
    );
  }
}

class _UploadFileSection extends StatelessWidget {
  final bool isCompanySelected;
  final int uploadSizeLimit;

  const _UploadFileSection({required this.isCompanySelected, required this.uploadSizeLimit});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Step 2: Upload Completed File",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 6),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey.withAlpha(40),
            borderRadius: BorderRadius.circular(16),
          ),
          // child: _FileSelectedSection(
          //   fileName: "Sample File.xlsx",
          //   onFileRemove: () {
          //
          //   },
          // ),
          child: _NoFileSelectedSection(isCompanySelected: isCompanySelected),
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

  const _NoFileSelectedSection({required this.isCompanySelected});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.file_present_outlined,
          size: 80,
          color: Colors.grey.withAlpha(120),
        ),
        const SizedBox(height: 12),
        const Text(
          "No file chosen",
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: !isCompanySelected ? null :
            () {

            },
          child: const Text("Choose File"),
        ),
      ],
    );
  }
}

class _FileSelectedSection extends StatelessWidget {
  final String fileName;
  final void Function() onFileRemove;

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
            style: Theme.of(context).textTheme.bodyMedium,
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
          BulletListWithTitle(items: requirements.items, color: textColor),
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
