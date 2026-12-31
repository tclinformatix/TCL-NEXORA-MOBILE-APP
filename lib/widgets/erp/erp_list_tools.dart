import 'package:material_ui/material_ui.dart';

import '../../models/common/bulk_upload_models.dart';
import '../../providers/common/erp_report_export.dart';
import '../../repositories/common/bulk_upload_repository.dart';
import '../bulk_upload/bulk_upload_modals.dart';
import '../dialogs/app_sheet.dart';
import '../general/details_app_bar_actions.dart';

/// The export and bulk upload actions of an ERP master's list, for its app bar
/// ([buildDetailsAppBarActions] draws them).

/// "Export PDF" and "Export Excel". A spinner stands in while one is saved.
DetailsBarAction erpExportAction({
  required bool exporting,
  required ValueChanged<ReportFileFormat> onExport,
}) => DetailsBarAction(
  label: 'Export',
  icon: Icons.download_rounded,
  loading: exporting,
  menu: [
    DetailsBarMenuEntry(
      label: 'Export PDF',
      icon: Icons.picture_as_pdf_outlined,
      onSelected: () => onExport(ReportFileFormat.pdf),
    ),
    DetailsBarMenuEntry(
      label: 'Export Excel',
      icon: Icons.table_view_outlined,
      onSelected: () => onExport(ReportFileFormat.excel),
    ),
  ],
);

/// "Bulk Upload" (for a user with a format they may upload in) and "Upload
/// History" (for anyone who sees the list, as on the web).
///
/// [noun] is what one record is called, as in "Bulk Upload UOM"; [intro] the
/// words before the company's name in the upload sheet; [rowNoun] what one row
/// of the file is, such as "unit". [onCompleted] runs once an import finishes,
/// to read the list again.
DetailsBarAction erpBulkAction(
  BuildContext context, {
  required BulkUploadRepository repository,
  required String companyId,
  required String companyName,
  required List<BulkUploadFormat> formats,
  required String noun,
  required String intro,
  required String rowNoun,
  required VoidCallback onCompleted,
}) {
  void open(Widget sheet) => showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => sheet,
  );

  return DetailsBarAction(
    label: 'Bulk',
    icon: Icons.layers_outlined,
    menu: [
      if (formats.isNotEmpty)
        DetailsBarMenuEntry(
          label: 'Bulk Upload',
          icon: Icons.upload_file_rounded,
          onSelected: () => open(
            BulkUploadModal(
              companyId: companyId,
              companyName: companyName,
              repository: repository,
              formats: formats,
              title: 'Bulk Upload $noun',
              intro: intro,
              rowNoun: rowNoun,
              onCompleted: (_) => onCompleted(),
            ),
          ),
        ),
      DetailsBarMenuEntry(
        label: 'Upload History',
        icon: Icons.manage_history_rounded,
        onSelected: () => open(
          BulkUploadHistoryModal(
            companyId: companyId,
            repository: repository,
            canImport: formats.isNotEmpty,
            title: '$noun Bulk Upload History',
            onCompleted: (_) => onCompleted(),
          ),
        ),
      ),
    ],
  );
}
