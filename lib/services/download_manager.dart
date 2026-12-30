import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:open_filex_plus/open_filex_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notification_service.dart';

class DownloadResult {
  final String fileName;
  final String? savedPath;

  const DownloadResult({required this.fileName, required this.savedPath});
}

/// Where a finished download is put: Android's Downloads through the app's
/// own channel, iOS's documents folder, or the file saver everywhere else.
enum DownloadTarget { android, ios, fileSaver }

typedef FileOpener = Future<OpenResult> Function(String path, {String? type});

class DownloadManager {
  final Dio _dio;
  final NotificationService _notifications;
  final DownloadTarget _target;
  final FileOpener _openFile;

  static const MethodChannel _platformFilesChannel = MethodChannel(
    'com.tclinformatix.nexora/files',
  );

  /// [target] and [openFile] default to the host's own; tests pass them.
  DownloadManager({
    required Dio dio,
    required NotificationService notifications,
    DownloadTarget? target,
    FileOpener? openFile,
  }) : _dio = dio,
       _notifications = notifications,
       _target = target ?? _hostTarget(),
       _openFile = openFile ?? _openWithPlatform;

  static DownloadTarget _hostTarget() {
    if (kIsWeb) return DownloadTarget.fileSaver;
    if (Platform.isAndroid) return DownloadTarget.android;
    if (Platform.isIOS) return DownloadTarget.ios;
    return DownloadTarget.fileSaver;
  }

  static Future<OpenResult> _openWithPlatform(String path, {String? type}) =>
      OpenFilex.open(path, type: type);

  String? _filenameFromContentDisposition(String? header) {
    if (header == null || header.isEmpty) return null;
    final match = RegExp(
      "filename\\*?=(?:UTF-8'')?\"?([^\";]+)\"?",
      caseSensitive: false,
    ).firstMatch(header);
    return match?.group(1);
  }

  String? _mimeTypeStringForExtension(String extension) {
    final ext = extension.toLowerCase();
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'csv':
        return 'text/csv';
      case 'json':
        return 'application/json';
      default:
        return null;
    }
  }

  MimeType _fileSaverMimeTypeForExtension(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return MimeType.pdf;
      case 'png':
        return MimeType.png;
      case 'jpg':
      case 'jpeg':
        return MimeType.jpeg;
      case 'gif':
        return MimeType.gif;
      case 'webp':
        return MimeType.webp;
      case 'bmp':
        return MimeType.bmp;
      case 'docx':
        return MimeType.microsoftWord;
      default:
        return MimeType.other;
    }
  }

  String _safeFileName(String fileName) {
    final name = p
        .basename(fileName.trim())
        .replaceAll(RegExp(r'[<>:"|?*]'), '_');
    return name.isEmpty || name == '.' ? 'document' : name;
  }

  Future<void> _openPath(String filePath, String fileName) async {
    final extension = p.extension(fileName).replaceFirst('.', '');
    final result = await _openFile(
      filePath,
      type: _mimeTypeStringForExtension(extension),
    );
    if (result.type != ResultType.done) {
      throw StateError(result.message);
    }
  }

  /// Opens a picked local file with the platform's default application.
  Future<void> openLocalFile({
    required String fileName,
    String? filePath,
    Uint8List? bytes,
  }) async {
    if (kIsWeb) {
      final uri = Uri.tryParse(filePath ?? '');
      if (uri == null || uri.scheme.isEmpty) {
        throw StateError('The selected file cannot be opened in this browser.');
      }
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!launched) throw StateError('Unable to open the selected file.');
      return;
    }

    var resolvedPath = filePath;
    if ((resolvedPath == null || resolvedPath.isEmpty) && bytes != null) {
      final previewDirectory = Directory(
        p.join((await getTemporaryDirectory()).path, 'NEXORA', 'previews'),
      );
      await previewDirectory.create(recursive: true);
      resolvedPath = p.join(previewDirectory.path, _safeFileName(fileName));
      await File(resolvedPath).writeAsBytes(bytes, flush: true);
    }
    if (resolvedPath == null || resolvedPath.isEmpty) {
      throw StateError('The selected file is no longer available.');
    }
    await _openPath(resolvedPath, fileName);
  }

  /// Downloads a remote file to temporary storage and opens it with the
  /// platform's default application. Web opens the remote URL in a new tab.
  Future<void> openRemoteFile({
    required String url,
    required String fileName,
    Map<String, dynamic>? headers,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      throw StateError('The document URL is invalid.');
    }
    if (kIsWeb) {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!launched) throw StateError('Unable to open the document.');
      return;
    }

    final previewDirectory = Directory(
      p.join((await getTemporaryDirectory()).path, 'NEXORA', 'previews'),
    );
    await previewDirectory.create(recursive: true);
    final safeName = _safeFileName(fileName);
    final previewPath = p.join(previewDirectory.path, safeName);
    final response = await _dio.download(
      url,
      previewPath,
      options: Options(
        headers: headers,
        responseType: ResponseType.bytes,
        extra: const {'requiresAuth': true},
      ),
    );
    final statusCode = response.statusCode;
    if (statusCode == null || statusCode < 200 || statusCode >= 300) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        error: 'Unable to load document (status $statusCode)',
        type: DioExceptionType.badResponse,
      );
    }
    await _openPath(previewPath, safeName);
  }

  /// Saves an arbitrary remote file using the same Downloads behavior as the
  /// app's report exports, inferring its MIME type from the file name.
  Future<DownloadResult> downloadFileToDownloads({
    required String url,
    required String fileName,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) {
    final extension = p.extension(fileName).replaceFirst('.', '');
    return downloadToDownloads(
      url: url,
      fileName: _safeFileName(fileName),
      mimeType: _fileSaverMimeTypeForExtension(extension),
      headers: headers,
      notificationId: notificationId,
      onProgress: onProgress,
    );
  }

  Future<String> _saveToAndroidDownloads({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
    String subDir = 'NEXORA',
  }) async {
    final savedRef = await _platformFilesChannel
        .invokeMethod<String>('saveToDownloads', {
          'bytes': Uint8List.fromList(bytes),
          'fileName': fileName,
          'mimeType': mimeType,
          'subDir': subDir,
        });

    if (savedRef == null || savedRef.isEmpty) {
      throw Exception('Failed to save file to Downloads');
    }

    return savedRef;
  }

  Future<DownloadResult> downloadToDownloads({
    required String url,
    required String fileName,
    required MimeType mimeType,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final id =
        notificationId ??
        DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);

    final tempDir = await getTemporaryDirectory();
    final tmpPath = p.join(tempDir.path, fileName);

    await _notifications.showDownloadIndeterminate(id: id, title: fileName);

    int lastProgressPercent = -1;

    String? savedPath;

    try {
      final res = await _dio.download(
        url,
        tmpPath,
        options: Options(
          headers: headers,
          responseType: ResponseType.bytes,
          extra: const {'requiresAuth': true},
        ),
        onReceiveProgress: (received, total) async {
          onProgress?.call(received, total);

          if (total <= 0) {
            await _notifications.showDownloadIndeterminate(
              id: id,
              title: fileName,
            );
            return;
          }

          final percent = ((received / total) * 100).clamp(0, 100).toInt();
          if (percent == lastProgressPercent) return;
          lastProgressPercent = percent;

          await _notifications.showDownloadProgress(
            id: id,
            title: fileName,
            progress: percent,
            maxProgress: 100,
          );
        },
      );

      if (res.statusCode == null ||
          res.statusCode! < 200 ||
          res.statusCode! >= 300) {
        throw DioException(
          requestOptions: res.requestOptions,
          response: res,
          error: 'Download failed with status ${res.statusCode}',
          type: DioExceptionType.badResponse,
        );
      }

      final disposition = res.headers.value('content-disposition');
      final resolvedFilename =
          _filenameFromContentDisposition(disposition) ?? fileName;

      final ext = p.extension(resolvedFilename).replaceFirst('.', '');
      final baseName = p.basenameWithoutExtension(resolvedFilename);
      final mimeTypeString =
          _mimeTypeStringForExtension(ext) ?? 'application/octet-stream';

      final String savedPathResult;
      if (_target == DownloadTarget.android) {
        final bytes = await File(tmpPath).readAsBytes();
        savedPathResult = await _saveToAndroidDownloads(
          bytes: bytes,
          fileName: '$baseName.$ext',
          mimeType: mimeTypeString,
          subDir: 'NEXORA',
        );
      } else if (_target == DownloadTarget.ios) {
        final docs = await getApplicationDocumentsDirectory();
        final dir = Directory(p.join(docs.path, 'NEXORA'));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final outPath = p.join(dir.path, '$baseName.$ext');
        await File(tmpPath).copy(outPath);
        savedPathResult = outPath;
      } else {
        savedPathResult = await FileSaver.instance.saveFile(
          name: baseName,
          filePath: tmpPath,
          fileExtension: ext,
          mimeType: mimeType,
        );
      }

      savedPath = savedPathResult;

      await _notifications.showDownloadCompleted(
        id: id,
        title: 'Download complete',
        body: resolvedFilename,
        filePath: savedPathResult,
        mimeType: mimeTypeString,
      );

      return DownloadResult(
        fileName: resolvedFilename,
        savedPath: savedPathResult,
      );
    } catch (e) {
      await _notifications.showDownloadFailed(
        id: id,
        title: 'Download failed',
        body: fileName,
      );
      CustomToast.showToast(
        'Download failed${savedPath != null ? ' for:\n$fileName.${savedPath.split('.').last}' : ':\n$e'}',
        type: ToastType.error,
      );
      rethrow;
    } finally {
      if (!kIsWeb) {
        final shouldDeleteTemp = savedPath != null && savedPath != tmpPath;
        if (shouldDeleteTemp) {
          try {
            final tmpFile = File(tmpPath);
            if (await tmpFile.exists()) {
              await tmpFile.delete();
            }
          } catch (_) {}
        }
      }
    }
  }
}
