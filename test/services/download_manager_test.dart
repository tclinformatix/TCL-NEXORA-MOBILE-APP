import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/services/notification_service.dart';
import 'package:open_filex_plus/open_filex_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_server.dart';

/// Every folder path_provider hands out, under one temporary root, so no test
/// ever writes to the real Downloads.
class _Folders extends PathProviderPlatform {
  final Directory root;

  _Folders(this.root);

  String _sub(String name) =>
      (Directory(p.join(root.path, name))..createSync(recursive: true)).path;

  @override
  Future<String?> getTemporaryPath() async => _sub('temp');

  @override
  Future<String?> getDownloadsPath() async => _sub('downloads');

  @override
  Future<String?> getApplicationDocumentsPath() async => _sub('documents');
}

/// The download notifications, in the order they were shown.
class _Notifications extends NotificationService {
  final shown = <String>[];
  final progress = <int>[];
  String? completedPath;
  String? completedMimeType;

  @override
  Future<void> showDownloadIndeterminate({
    required int id,
    required String title,
  }) async => shown.add('indeterminate');

  @override
  Future<void> showDownloadProgress({
    required int id,
    required String title,
    required int progress,
    required int maxProgress,
  }) async {
    shown.add('progress');
    this.progress.add(progress);
  }

  @override
  Future<void> showDownloadCompleted({
    required int id,
    required String title,
    required String body,
    required String filePath,
    String? mimeType,
  }) async {
    shown.add('completed');
    completedPath = filePath;
    completedMimeType = mimeType;
  }

  @override
  Future<void> showDownloadFailed({
    required int id,
    required String title,
    required String body,
  }) async => shown.add('failed');
}

class _Opened {
  final String path;
  final String? type;

  _Opened(this.path, this.type);
}

const _filesChannel = MethodChannel('com.tclinformatix.nexora/files');

final _pdf = Uint8List.fromList(utf8.encode('%PDF-1.7 payslip'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late FakeServer server;
  late _Notifications notifications;
  late List<_Opened> opened;
  late OpenResult openResult;

  DownloadManager manager([DownloadTarget target = DownloadTarget.fileSaver]) =>
      DownloadManager(
        dio: server.dio(),
        notifications: notifications,
        target: target,
        openFile: (path, {type}) async {
          opened.add(_Opened(path, type));
          return openResult;
        },
      );

  Directory folder(String name) => Directory(p.join(root.path, name));

  List<String> filesIn(String name) {
    final dir = folder(name);
    if (!dir.existsSync()) return const [];
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => p.relative(f.path, from: dir.path))
        .toList();
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('nexora_downloads_');
    PathProviderPlatform.instance = _Folders(root);
    server = FakeServer();
    notifications = _Notifications();
    opened = [];
    openResult = OpenResult(type: ResultType.done, message: 'done');
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_filesChannel, null);
    root.deleteSync(recursive: true);
  });

  group('saving to Downloads', () {
    test(
      'keeps the bytes, takes the server\'s file name and tidies up',
      () async {
        server.on(
          'GET',
          '/payslips/7/pdf/',
          (_) => FakeResponse(200, _pdf, {
            'content-disposition':
                'attachment; filename="Payslip_Nov_2026.pdf"',
          }),
        );

        final result = await manager().downloadToDownloads(
          url: 'https://api.test/api/payslips/7/pdf/',
          fileName: 'payslip.pdf',
          mimeType: MimeType.pdf,
          headers: const {'X-Company': 'TCL'},
          notificationId: 1,
        );

        expect(result.fileName, 'Payslip_Nov_2026.pdf');
        expect(
          result.savedPath,
          p.join(folder('downloads').path, 'Payslip_Nov_2026.pdf'),
        );
        expect(File(result.savedPath!).readAsBytesSync(), _pdf);
        expect(server.requests.single.headers['X-Company'], 'TCL');
        // The temporary copy is gone once the file is saved.
        expect(filesIn('temp'), isEmpty);
        expect(notifications.shown.first, 'indeterminate');
        expect(notifications.shown.last, 'completed');
        expect(notifications.completedPath, result.savedPath);
        expect(notifications.completedMimeType, 'application/pdf');
      },
    );

    test('keeps the asked-for name when the server gives none', () async {
      server.on('GET', '/export/', (_) => FakeResponse(200, _pdf));

      final result = await manager().downloadToDownloads(
        url: 'https://api.test/api/export/',
        fileName: 'Voucher_JV-1.xlsx',
        mimeType: MimeType.microsoftExcel,
      );

      expect(result.fileName, 'Voucher_JV-1.xlsx');
      expect(filesIn('downloads'), ['Voucher_JV-1.xlsx']);
      expect(
        notifications.completedMimeType,
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    });

    test('reads an RFC 5987 file name', () async {
      server.on(
        'GET',
        '/export/',
        (_) => FakeResponse(200, _pdf, {
          'content-disposition': "attachment; filename*=UTF-8''Report.csv",
        }),
      );

      final result = await manager().downloadToDownloads(
        url: 'https://api.test/api/export/',
        fileName: 'x.csv',
        mimeType: MimeType.csv,
      );

      expect(result.fileName, 'Report.csv');
      expect(notifications.completedMimeType, 'text/csv');
    });

    test('reports progress up to 100 percent', () async {
      server.on(
        'GET',
        '/big/',
        (_) => FakeResponse(200, Uint8List(64 * 1024), {
          'content-length': '${64 * 1024}',
        }),
      );
      final received = <int>[];

      await manager().downloadToDownloads(
        url: 'https://api.test/api/big/',
        fileName: 'big.pdf',
        mimeType: MimeType.pdf,
        onProgress: (bytes, _) => received.add(bytes),
      );

      expect(received.last, 64 * 1024);
      expect(notifications.progress.last, 100);
    });

    test(
      'on Android hands the bytes to the app\'s Downloads channel',
      () async {
        MethodCall? call;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_filesChannel, (c) async {
              call = c;
              return 'content://downloads/NEXORA/Payslip.pdf';
            });
        server.on('GET', '/pdf/', (_) => FakeResponse(200, _pdf));

        final result = await manager(DownloadTarget.android)
            .downloadToDownloads(
              url: 'https://api.test/api/pdf/',
              fileName: 'Payslip.pdf',
              mimeType: MimeType.pdf,
            );

        expect(call!.method, 'saveToDownloads');
        final args = call!.arguments as Map;
        expect(args['bytes'], _pdf);
        expect(args['fileName'], 'Payslip.pdf');
        expect(args['mimeType'], 'application/pdf');
        expect(args['subDir'], 'NEXORA');
        expect(result.savedPath, 'content://downloads/NEXORA/Payslip.pdf');
        expect(notifications.completedPath, result.savedPath);
        expect(filesIn('temp'), isEmpty);
      },
    );

    test('on iOS copies into the app\'s documents', () async {
      server.on('GET', '/pdf/', (_) => FakeResponse(200, _pdf));

      final result = await manager(DownloadTarget.ios).downloadToDownloads(
        url: 'https://api.test/api/pdf/',
        fileName: 'Payslip.pdf',
        mimeType: MimeType.pdf,
      );

      expect(
        result.savedPath,
        p.join(folder('documents').path, 'NEXORA', 'Payslip.pdf'),
      );
      expect(File(result.savedPath!).readAsBytesSync(), _pdf);
    });

    test(
      'a file name from the caller cannot leave the Downloads folder',
      () async {
        server.on('GET', '/pdf/', (_) => FakeResponse(200, _pdf));

        final result = await manager().downloadFileToDownloads(
          url: 'https://api.test/api/pdf/',
          fileName: '../../etc/pass<wd>.pdf',
        );

        expect(result.fileName, 'pass_wd_.pdf');
        expect(filesIn('downloads'), ['pass_wd_.pdf']);
        expect(notifications.completedMimeType, 'application/pdf');
      },
    );
  });

  group('a download that fails', () {
    Future<void> withToasts(
      WidgetTester tester,
      Future<void> Function() body,
    ) async {
      await tester.pumpWidget(
        const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
      );
      await tester.runAsync(body);
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('a refusal saves nothing and says it failed', (tester) async {
      server.on(
        'GET',
        '/pdf/',
        (_) => const FakeResponse(403, {'detail': 'No.'}),
      );

      await withToasts(tester, () async {
        await expectLater(
          manager().downloadToDownloads(
            url: 'https://api.test/api/pdf/',
            fileName: 'Payslip.pdf',
            mimeType: MimeType.pdf,
          ),
          throwsA(
            isA<DioException>().having(
              (e) => e.response?.statusCode,
              'status',
              403,
            ),
          ),
        );
      });

      expect(filesIn('downloads'), isEmpty);
      expect(notifications.shown, isNot(contains('completed')));
      expect(notifications.shown.last, 'failed');
    });

    testWidgets('Android refusing to save is a failure too', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_filesChannel, (_) async => null);
      server.on('GET', '/pdf/', (_) => FakeResponse(200, _pdf));

      await withToasts(tester, () async {
        await expectLater(
          manager(DownloadTarget.android).downloadToDownloads(
            url: 'https://api.test/api/pdf/',
            fileName: 'Payslip.pdf',
            mimeType: MimeType.pdf,
          ),
          throwsException,
        );
      });

      expect(notifications.shown.last, 'failed');
    });
  });

  group('opening a picked file', () {
    test('writes the bytes to a preview and opens it as its type', () async {
      await manager().openLocalFile(fileName: 'scan.pdf', bytes: _pdf);

      final preview = p.join(
        folder('temp').path,
        'NEXORA',
        'previews',
        'scan.pdf',
      );
      expect(File(preview).readAsBytesSync(), _pdf);
      expect(opened.single.path, preview);
      expect(opened.single.type, 'application/pdf');
    });

    test('opens a file that is already on disk where it is', () async {
      await manager().openLocalFile(
        fileName: 'a.xlsx',
        filePath: '/data/a.xlsx',
      );

      expect(opened.single.path, '/data/a.xlsx');
      expect(filesIn('temp'), isEmpty);
    });

    test('without a path or bytes there is nothing to open', () async {
      await expectLater(
        manager().openLocalFile(fileName: 'gone.pdf'),
        throwsA(isA<StateError>()),
      );
      expect(opened, isEmpty);
    });

    test('no app to open it with is reported', () async {
      openResult = OpenResult(type: ResultType.noAppToOpen, message: 'No app');

      await expectLater(
        manager().openLocalFile(fileName: 'a.pdf', bytes: _pdf),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', 'No app'),
        ),
      );
    });
  });

  group('opening a remote document', () {
    test('downloads it to a preview and opens it', () async {
      server.on('GET', '/files/contract.pdf', (_) => FakeResponse(200, _pdf));

      await manager().openRemoteFile(
        url: 'https://api.test/api/files/contract.pdf',
        fileName: 'contract.pdf',
      );

      final preview = p.join(
        folder('temp').path,
        'NEXORA',
        'previews',
        'contract.pdf',
      );
      expect(File(preview).readAsBytesSync(), _pdf);
      expect(opened.single.path, preview);
    });

    test('a refused document is not opened', () async {
      server.on(
        'GET',
        '/files/x.pdf',
        (_) => const FakeResponse(404, {'detail': 'gone'}),
      );

      await expectLater(
        manager().openRemoteFile(
          url: 'https://api.test/api/files/x.pdf',
          fileName: 'x.pdf',
        ),
        throwsA(isA<DioException>()),
      );
      expect(opened, isEmpty);
    });

    test(
      'an address that is not a URL is refused before any request',
      () async {
        await expectLater(
          manager().openRemoteFile(url: 'not a url', fileName: 'x.pdf'),
          throwsA(isA<StateError>()),
        );
        expect(server.requests, isEmpty);
      },
    );
  });
}
