import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// One request the app sent, as the fake server saw it.
class RecordedRequest {
  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final Object? body;

  RecordedRequest(this.method, this.uri, this.headers, this.body);

  String get path => uri.path;
}

/// What the fake server answers: JSON, or raw bytes for a file.
class FakeResponse {
  final int status;
  final Object? body;

  /// Extra response headers, such as `content-disposition`.
  final Map<String, String> headers;

  const FakeResponse(this.status, [this.body, this.headers = const {}]);
}

typedef FakeHandler = FakeResponse? Function(RecordedRequest request);

/// A Dio adapter that answers from Dart instead of the network.
///
/// Every request is recorded in [requests]. Handlers are tried newest first;
/// the first non-null answer wins, and a request nothing answers gets a 404.
///
/// ```dart
/// final server = FakeServer()..on('GET', '/api/x/', (_) => FakeResponse(200, {'a': 1}));
/// final api = ApiService(authStorage: storage, dio: server.dio());
/// ```
class FakeServer implements HttpClientAdapter {
  final requests = <RecordedRequest>[];
  final _handlers = <FakeHandler>[];

  /// Answers [method] requests whose path ends with [pathSuffix].
  void on(
    String method,
    String pathSuffix,
    FakeResponse Function(RecordedRequest) answer,
  ) => handle(
    (r) => r.method == method && r.path.endsWith(pathSuffix) ? answer(r) : null,
  );

  void handle(FakeHandler handler) => _handlers.insert(0, handler);

  /// A Dio set up as the app's own, talking to this server.
  Dio dio({String baseUrl = 'https://api.test/api'}) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      validateStatus: (_) => true,
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  )..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Object? body = options.data;
    if (requestStream != null) {
      final bytes = await requestStream.expand((c) => c).toList();
      final text = utf8.decode(bytes);
      try {
        body = jsonDecode(text);
      } on FormatException {
        body = text;
      }
    }
    final request = RecordedRequest(
      options.method,
      options.uri,
      Map.of(options.headers),
      body,
    );
    requests.add(request);

    FakeResponse? answer;
    for (final handler in _handlers) {
      answer = handler(request);
      if (answer != null) break;
    }
    answer ??= const FakeResponse(404, {'detail': 'Not found.'});

    final payload = answer.body;
    final headers = {
      Headers.contentTypeHeader: [
        payload is Uint8List
            ? 'application/octet-stream'
            : Headers.jsonContentType,
      ],
      for (final e in answer.headers.entries) e.key.toLowerCase(): [e.value],
    };
    if (payload is Uint8List) {
      return ResponseBody.fromBytes(payload, answer.status, headers: headers);
    }
    return ResponseBody.fromString(
      payload is String ? payload : jsonEncode(payload),
      answer.status,
      headers: headers,
    );
  }

  @override
  void close({bool force = false}) {}
}
