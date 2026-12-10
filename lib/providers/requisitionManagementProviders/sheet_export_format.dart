import 'package:file_saver/file_saver.dart';

/// The formats a day's sheet can be downloaded in.
enum SheetExportFormat {
  pdf('pdf', 'pdf', MimeType.pdf),
  excel('excel', 'xlsx', MimeType.microsoftExcel),
  image('image', 'png', MimeType.png);

  /// The export's URL segment, the file's extension and its type.
  final String path;
  final String extension;
  final MimeType mimeType;

  const SheetExportFormat(this.path, this.extension, this.mimeType);
}
