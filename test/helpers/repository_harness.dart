import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/utils/api_exception.dart';

import 'fake_server.dart';

/// What the fake server says when a case is made to fail.
const serverRefusal = {'message': 'Server says no'};

/// The smallest audit-history answer the history models accept.
const historyOk = {'history': <dynamic>[], 'total_changes': 0};

/// A page of a list endpoint with nothing on it.
const emptyPage = {
  'count': 0,
  'next': null,
  'previous': null,
  'results': <dynamic>[],
};

/// The default expectation for a refused request: an [ApiException] that
/// carries the status and the server's own message.
final Matcher throwsServerRefusal = throwsA(
  isA<ApiException>()
      .having((e) => e.statusCode, 'statusCode', 400)
      .having((e) => e.message, 'message', 'Server says no'),
);

/// One endpoint of a repository: a row of a table-driven test.
class ApiCase<R> {
  /// The repository method, as the test title reads it.
  final String name;

  /// Calls the method on the repository under test.
  final Future<Object?> Function(R repo) call;

  /// The HTTP method and the endpoint the request must go to. [path] may carry
  /// a query string; its parameters must then be sent too.
  final String method;
  final String path;

  /// Query parameters and body fields the request must carry (others may be
  /// there too). Values are compared as the server reads them: query values
  /// as strings, the body as JSON.
  final Map<String, Object?>? query;
  final Object? body;

  /// Which backend the request must reach; null: not checked.
  final BackendSource? backend;

  /// What the server answers on success, and a check on what the method
  /// returns from it.
  final Object? ok;
  final int okStatus;
  final void Function(Object? result)? expect;

  /// What a 400 with [serverRefusal] must give, as a matcher on the call's
  /// future: [throwsServerRefusal] unless the method reports failure in some
  /// other way. Null: not tested.
  final Matcher? refused;

  ApiCase(
    this.name,
    this.call, {
    required this.method,
    required this.path,
    this.query,
    this.body,
    this.backend,
    this.ok = const <String, dynamic>{},
    this.okStatus = 200,
    this.expect,
    Matcher? refused,
    bool skipRefusal = false,
  }) : refused = skipRefusal ? null : (refused ?? throwsServerRefusal);
}

/// A real [ApiService], auth interceptor and all, talking to a [FakeServer].
class RepositoryHarness {
  final server = FakeServer();
  late final ApiService api;
  FakeResponse reply = const FakeResponse(200, <String, dynamic>{});

  RepositoryHarness() {
    FlutterSecureStorage.setMockInitialValues({});
    api = ApiService(
      authStorage: AuthStorage(),
      // The HRM base, as the app uses; ERP calls set their own (port 4000).
      dio: server.dio(baseUrl: BackendConfig.apiBaseUrl(BackendSource.hrm)),
    );
    server.handle((_) => reply);
  }

  RecordedRequest get last => server.requests.last;

  void dispose() => api.dispose();
}

int _portOf(BackendSource backend) =>
    Uri.parse(BackendConfig.apiBaseUrl(backend)).port;

/// Generates, for every case, a test that the request is the right one and
/// its answer is read, and a test that a refusal is reported.
void testRepository<R>(
  R Function(ApiService api) create,
  List<ApiCase<R>> cases,
) {
  late RepositoryHarness harness;
  late R repo;

  setUp(() {
    harness = RepositoryHarness();
    repo = create(harness.api);
  });
  tearDown(() => harness.dispose());

  for (final c in cases) {
    test(
      '${c.name} sends ${c.method} ${c.path} and reads the answer',
      () async {
        harness.reply = FakeResponse(c.okStatus, c.ok);

        final result = await c.call(repo);

        expect(
          harness.server.requests,
          isNotEmpty,
          reason: 'no request was sent',
        );
        final request = harness.last;
        expect(request.method, c.method);
        final expected = Uri.parse(c.path);
        expect(request.path, endsWith(expected.path));
        final query = {...expected.queryParameters, ...?c.query};
        query.forEach((key, value) {
          expect(
            request.uri.queryParametersAll[key]?.join(','),
            value is List ? value.join(',') : value?.toString(),
            reason: 'query parameter $key',
          );
        });
        if (c.body != null) {
          expect(request.body, _containing(c.body));
        }
        if (c.backend != null) {
          expect(request.uri.port, _portOf(c.backend!), reason: 'backend');
        }
        c.expect?.call(result);
        _record(
          c.method,
          request.uri,
          c.okStatus,
          c.ok,
          '$R',
          c.name.split(' ').first,
        );
      },
    );

    if (c.refused != null) {
      test('${c.name} reports a refusal', () async {
        harness.reply = const FakeResponse(400, serverRefusal);
        await expectLater(c.call(repo), c.refused);
      });
    }
  }
}

/// A body containing at least [expected]: a map's listed keys with equal
/// values, or anything else equal (or matching, for a [Matcher]).
Matcher _containing(Object? expected) {
  if (expected is Matcher) return expected;
  if (expected is Map) {
    return allOf([
      for (final e in expected.entries) containsPair(e.key, e.value),
    ]);
  }
  return equals(expected);
}

/// A picked file the repositories can upload: off the web they read it from
/// its path, so it is written to a temporary folder.
PlatformFile tempUpload(String name, [String content = 'col_a,col_b\n1,2\n']) {
  final dir = Directory.systemTemp.createTempSync('nexora_upload_');
  final file = File('${dir.path}/$name')..writeAsStringSync(content);
  return _TempFile(file);
}

/// A file on disk, as a picker would hand it over.
final class _TempFile extends PlatformFile {
  final File _file;

  _TempFile(this._file);

  @override
  String get name => _file.uri.pathSegments.last;

  @override
  Uri get uri => _file.uri;

  @override
  XFile get xFile => XFile(_file.path, name: name);

  @override
  int? lengthSync() => _file.lengthSync();

  @override
  Future<int?> length() async => _file.lengthSync();

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Stream<Uint8List> readAsByteStream() =>
      _file.openRead().map(Uint8List.fromList);
}

/// With NEXORA_RECORD_BACKEND set to a folder, every answer a repository test
/// reads is written there, one JSON line per request; tool/build_sample_backend.dart
/// turns them into the sample backend the page tests serve.
void _record(
  String method,
  Uri uri,
  int status,
  Object? body,
  String repository,
  String call,
) {
  final dir = Platform.environment['NEXORA_RECORD_BACKEND'];
  if (dir == null || dir.isEmpty || status >= 300) return;
  final String line;
  try {
    line = jsonEncode({
      'method': method,
      'path': uri.path,
      'backend': uri.port == _portOf(BackendSource.erp) ? 'erp' : 'hrm',
      'body': body,
      // Which repository method read it: what model the answer must fit.
      'repository': repository,
      'call': call,
    });
  } on JsonUnsupportedObjectError {
    return; // A file, not JSON.
  }
  File(
    '$dir/$pid.jsonl',
  ).writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}
