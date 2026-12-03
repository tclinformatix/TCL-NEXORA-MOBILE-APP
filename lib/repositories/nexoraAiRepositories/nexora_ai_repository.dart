import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../models/nexoraAi/nexora_ai_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import 'nexora_ai_stream.dart';

/// The Nexora AI service (TCL-AGENTIC-AI). Authenticates with the HRM token
/// through [ApiService]'s interceptor, which also refreshes it on a 401.
class NexoraAiRepository {
  final ApiService _apiService;
  final DownloadManager? _downloadManager;
  final BackendSource backend;

  NexoraAiRepository({
    required ApiService apiService,
    DownloadManager? downloadManager,
    this.backend = BackendSource.ai,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  bool _isOk(int? code) => code != null && code >= 200 && code < 300;

  NexoraAiException _refused(Response<dynamic> response, String fallback) {
    final decoded = _apiService.safeDecode(response.data);
    return NexoraAiException(
      statusCode: response.statusCode,
      message: nexoraAiErrorMessage(decoded, fallback),
      details: decoded is Map<String, dynamic> ? decoded : null,
      retryAfter: _retryAfter(decoded, response.headers),
    );
  }

  int? _retryAfter(dynamic body, Headers headers) {
    if (body is Map) {
      final value = body['retry_after'];
      final seconds = value is num ? value.toInt() : int.tryParse('$value');
      if (seconds != null && seconds > 0) return seconds;
    }
    final header = int.tryParse(headers.value('retry-after') ?? '');
    return header != null && header > 0 ? header : null;
  }

  Future<NexoraAiConversationPage> listConversations({int page = 1}) async {
    final response = await _apiService.get(
      ApiEndpoints.nexoraAiConversations,
      queryParams: page > 1 ? {'page': page} : null,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _refused(response, 'Your conversations could not be loaded.');
    }
    return NexoraAiConversationPage.fromJson(
      _apiService.safeDecode(response.data),
    );
  }

  Future<NexoraAiConversation> createConversation() async {
    final response = await _apiService.post(
      ApiEndpoints.nexoraAiConversations,
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode) || decoded is! Map<String, dynamic>) {
      throw _refused(response, 'A new conversation could not be started.');
    }
    return NexoraAiConversation.fromJson(decoded);
  }

  Future<NexoraAiThread> getConversation(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.nexoraAiConversation(id),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode) || decoded is! Map<String, dynamic>) {
      throw _refused(response, 'This conversation could not be opened.');
    }
    return NexoraAiThread.fromJson(decoded);
  }

  /// An empty [title] hands the thread back to the service to name.
  Future<NexoraAiConversation> renameConversation(
    String id,
    String title,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.nexoraAiConversation(id),
      data: {'title': title},
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode) || decoded is! Map<String, dynamic>) {
      throw _refused(response, 'The conversation could not be renamed.');
    }
    return NexoraAiConversation.fromJson(decoded);
  }

  /// Archives the thread: it leaves the list, the server keeps it.
  Future<void> archiveConversation(String id) async {
    final response = await _apiService.delete(
      ApiEndpoints.nexoraAiConversation(id),
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _refused(response, 'The conversation could not be removed.');
    }
  }

  /// Uploads one file for the next message of [conversationId]. The service
  /// decides from the bytes what it accepts (PDF, Office, images, text).
  Future<NexoraAiAttachment> uploadAttachment({
    required String conversationId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final form = FormData.fromMap({
      'conversation_id': conversationId,
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final response = await _apiService.dio.post<dynamic>(
      ApiEndpoints.nexoraAiAttachments,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: {'requiresAuth': true, 'backend': backend},
      ),
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode) || decoded is! Map<String, dynamic>) {
      throw _refused(response, 'Upload failed.');
    }
    return NexoraAiAttachment.fromJson(decoded);
  }

  /// Opens a file attached to the conversation (it needs the token, so it is
  /// fetched, not linked to).
  Future<void> openAttachment(NexoraAiAttachment file) async {
    final manager = _downloadManager;
    if (manager == null) throw StateError('Files cannot be opened here.');
    await manager.openRemoteFile(
      url: _apiService.absoluteUrl(
        backend: backend,
        endpoint: ApiEndpoints.nexoraAiAttachmentFile(file.id),
      ),
      fileName: file.originalName,
    );
  }

  /// Sends a message and streams the reply's events. [cancelToken] stops it:
  /// the server keeps what was written so far and marks the turn cancelled.
  Stream<NexoraAiStreamEvent> streamMessage({
    required String conversationId,
    required String content,
    List<String> attachmentIds = const [],
    CancelToken? cancelToken,
  }) async* {
    final response = await _postStream(
      ApiEndpoints.nexoraAiStream(conversationId),
      {'content': content, 'attachment_ids': attachmentIds},
      cancelToken,
    );
    if (!_isOk(response.statusCode)) {
      throw await _refusedStream(
        response,
        'The assistant could not be reached. Please try again.',
      );
    }
    yield* nexoraAiSseEvents(response.data!.stream);
  }

  /// Answers a card and streams what happens next. [idempotencyKey] is new per
  /// tap, so a retried tap replays instead of acting twice; a replay comes
  /// back as plain JSON, which is turned into its `interaction_resolved`.
  Stream<NexoraAiStreamEvent> respondToInteraction({
    required String conversationId,
    required String interactionId,
    required String optionId,
    Map<String, dynamic> values = const {},
    required String idempotencyKey,
    CancelToken? cancelToken,
  }) async* {
    final response = await _postStream(
      ApiEndpoints.nexoraAiRespond(conversationId, interactionId),
      {
        'option_id': optionId,
        'values': values,
        'idempotency_key': idempotencyKey,
      },
      cancelToken,
    );
    if (!_isOk(response.statusCode)) {
      throw await _refusedStream(
        response,
        'That could not be completed, and nothing was changed. Please try again.',
      );
    }
    final contentType = response.headers.value(Headers.contentTypeHeader) ?? '';
    if (!contentType.contains('text/event-stream')) {
      final body = _decodeJson(await _readAll(response.data!.stream));
      yield NexoraAiStreamEvent('interaction_resolved', {
        'interaction_id': interactionId,
        'status': body is Map && body['status'] != null
            ? body['status'].toString()
            : 'answered',
        if (body is Map && body['outcome'] != null) 'outcome': body['outcome'],
      });
      return;
    }
    yield* nexoraAiSseEvents(response.data!.stream);
  }

  Future<Response<ResponseBody>> _postStream(
    String endpoint,
    Map<String, dynamic> body,
    CancelToken? cancelToken,
  ) {
    return _apiService.dio.post<ResponseBody>(
      endpoint,
      data: body,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        headers: const {'Accept': 'text/event-stream'},
        extra: {'requiresAuth': true, 'backend': backend},
      ),
    );
  }

  Future<NexoraAiException> _refusedStream(
    Response<ResponseBody> response,
    String fallback,
  ) async {
    final stream = response.data?.stream;
    final body = stream == null ? null : _decodeJson(await _readAll(stream));
    return NexoraAiException(
      statusCode: response.statusCode,
      message: nexoraAiErrorMessage(body, fallback),
      details: body is Map<String, dynamic> ? body : null,
      retryAfter: _retryAfter(body, response.headers),
    );
  }

  Future<String> _readAll(Stream<List<int>> stream) =>
      stream.cast<List<int>>().transform(utf8.decoder).join();

  dynamic _decodeJson(String text) {
    if (text.trim().isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }
}
