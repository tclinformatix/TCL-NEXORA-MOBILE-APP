import 'package:file_picker/file_picker.dart';

import '../widgets/general/show_toast_message.dart';

/// Lets the user pick files of [extensions] and returns the ones no larger than
/// [maxMegabytes]; oversized files are skipped with a warning toast.
Future<List<PlatformFile>> pickDocuments({
  required List<String> extensions,
  required int maxMegabytes,
}) async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: extensions,
  );
  if (files.isEmpty) return const [];

  final oversized = <String>[];
  final accepted = <PlatformFile>[];
  for (final file in files) {
    final size = await file.length();
    if (size == null) {
      CustomToast.showToast('Failed to get file size', type: ToastType.error);
      return const [];
    }
    if (size > maxMegabytes * 1024 * 1024) {
      oversized.add(file.name);
    } else {
      accepted.add(file);
    }
  }
  if (oversized.isNotEmpty) {
    CustomToast.showToast(
      '${oversized.join(', ')} exceed${oversized.length == 1 ? 's' : ''} the ${maxMegabytes}MB limit and was not added',
      type: ToastType.warning,
    );
  }
  return accepted;
}
