import 'package:material_ui/material_ui.dart';

import '../../models/common/bulk_upload_models.dart';
import '../../providers/common/erp_report_export.dart';
import '../../repositories/common/bulk_upload_repository.dart';
import '../bulk_upload/bulk_upload_modals.dart';
import '../dialogs/app_sheet.dart';

/// The app-bar menus of an ERP master's list: its report files and its bulk
/// upload.

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) =>
      Row(spacing: 8, children: [Icon(icon, size: 18), Text(label)]);
}

/// "Export PDF" and "Export Excel". A spinner stands in while one is saved.
class ErpExportMenu extends StatelessWidget {
  final bool exporting;
  final ValueChanged<ReportFileFormat> onExport;

  const ErpExportMenu({
    super.key,
    required this.exporting,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) => PopupMenuButton<ReportFileFormat>(
    tooltip: 'Export',
    enabled: !exporting,
    position: PopupMenuPosition.under,
    onSelected: onExport,
    icon: exporting
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.download_rounded),
    itemBuilder: (_) => const [
      PopupMenuItem(
        value: ReportFileFormat.pdf,
        child: _MenuRow(
          icon: Icons.picture_as_pdf_outlined,
          label: 'Export PDF',
        ),
      ),
      PopupMenuItem(
        value: ReportFileFormat.excel,
        child: _MenuRow(icon: Icons.table_view_outlined, label: 'Export Excel'),
      ),
    ],
  );
}

enum _BulkChoice { upload, history }

/// "Bulk Upload" (for a user with a format they may upload in) and "Upload
/// History" (for anyone who sees the list, as on the web).
class ErpBulkMenu extends StatelessWidget {
  final BulkUploadRepository repository;
  final String companyId;
  final String companyName;
  final List<BulkUploadFormat> formats;

  /// What one record is called, as in "Bulk Upload UOM".
  final String noun;

  /// The words before the company's name in the upload sheet.
  final String intro;

  /// What one row of the file is, such as "unit".
  final String rowNoun;

  /// Runs once an import finishes, to read the list again.
  final VoidCallback onCompleted;

  const ErpBulkMenu({
    super.key,
    required this.repository,
    required this.companyId,
    required this.companyName,
    required this.formats,
    required this.noun,
    required this.intro,
    required this.rowNoun,
    required this.onCompleted,
  });

  void _open(BuildContext context, Widget sheet) => showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => sheet,
  );

  @override
  Widget build(BuildContext context) => PopupMenuButton<_BulkChoice>(
    tooltip: 'Bulk',
    icon: const Icon(Icons.layers_outlined),
    position: PopupMenuPosition.under,
    onSelected: (choice) => _open(context, switch (choice) {
      _BulkChoice.upload => BulkUploadModal(
        companyId: companyId,
        companyName: companyName,
        repository: repository,
        formats: formats,
        title: 'Bulk Upload $noun',
        intro: intro,
        rowNoun: rowNoun,
        onCompleted: (_) => onCompleted(),
      ),
      _BulkChoice.history => BulkUploadHistoryModal(
        companyId: companyId,
        repository: repository,
        canImport: formats.isNotEmpty,
        title: '$noun Bulk Upload History',
        onCompleted: (_) => onCompleted(),
      ),
    }),
    itemBuilder: (_) => [
      if (formats.isNotEmpty)
        const PopupMenuItem(
          value: _BulkChoice.upload,
          child: _MenuRow(
            icon: Icons.upload_file_rounded,
            label: 'Bulk Upload',
          ),
        ),
      const PopupMenuItem(
        value: _BulkChoice.history,
        child: _MenuRow(
          icon: Icons.manage_history_rounded,
          label: 'Upload History',
        ),
      ),
    ],
  );
}
