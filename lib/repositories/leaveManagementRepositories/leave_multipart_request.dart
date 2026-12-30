import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../../services/api_service.dart';
import '../../utils/multipart_file.dart';

export '../../utils/multipart_file.dart';

/// Sends a leave-request create/update as `multipart/form-data`.
///
/// Built by hand with `FormData()` (not `FormData.fromMap`) so the payload has
/// exact control over the shape the leave endpoints expect: every scalar in
/// [fields], one repeated `documents` file part per attachment, and one
/// `removed_docs` field per removed document id. Shared by Employee Leave
/// Management and My Leave Requests, which take the same multipart shape.
Future<Response<dynamic>> sendLeaveMultipart({
  required ApiService apiService,
  required BackendSource backend,
  required String endpoint,
  required Map<String, String> fields,
  required List<PlatformFile> documents,
  List<int> removedDocumentIds = const [],
  String method = 'POST',
}) async {
  final url = apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  final formData = FormData();
  formData.fields.addAll(
    fields.entries.map((entry) => MapEntry(entry.key, entry.value)),
  );
  for (final id in removedDocumentIds) {
    formData.fields.add(MapEntry('removed_docs', id.toString()));
  }
  for (final file in documents) {
    formData.files.add(MapEntry('documents', await toMultipartFile(file)));
  }

  final options = Options(
    contentType: 'multipart/form-data',
    extra: const {'requiresAuth': true},
  );
  return method == 'PATCH'
      ? apiService.dio.patch<dynamic>(url, data: formData, options: options)
      : apiService.dio.post<dynamic>(url, data: formData, options: options);
}
