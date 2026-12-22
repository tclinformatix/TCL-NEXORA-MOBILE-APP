import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../providers/requisitionManagementProviders/sheet_export_format.dart';
import '../../../theme/app_theme.dart';
import '../utils/requisition_widgets.dart';

/// Picks the format to download a day's sheet in. Pops the choice.
class SheetExportModal extends StatelessWidget {
  final String title;

  /// What the file will cover, e.g. "10 Dec 2026 · All Projects".
  final String scope;

  const SheetExportModal({super.key, required this.title, required this.scope});

  static const _formats = [
    (
      SheetExportFormat.pdf,
      Icons.picture_as_pdf_rounded,
      'PDF',
      'Every row and column on one print-ready page',
    ),
    (
      SheetExportFormat.excel,
      Icons.table_chart_rounded,
      'Excel',
      'With live formulas for amounts and totals',
    ),
    (
      SheetExportFormat.image,
      Icons.image_rounded,
      'Image',
      'The same page as a picture, ready to share',
    ),
  ];

  static Future<SheetExportFormat?> show(
    BuildContext context, {
    required String title,
    required String scope,
  }) => showAppSheet<SheetExportFormat>(
    context: context,
    useSafeArea: true,
    requestFocus: false,
    builder: (_) => SheetExportModal(title: title, scope: scope),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.bodyMedium),
            Text(scope, style: theme.cardDetail),
            const SizedBox(height: 8),
            for (final (format, icon, label, detail) in _formats)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: AppTheme.primaryColor),
                title: Text(label, style: theme.cardTitle),
                subtitle: Text(detail, style: theme.cardDetail),
                onTap: () => Navigator.pop(context, format),
              ),
          ],
        ),
      ),
    );
  }
}
