import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'notification_service.dart';

class DownloadResult {
  final String fileName;
  final String? savedPath;

  const DownloadResult({required this.fileName, required this.savedPath});
}

class DownloadManager {
  final Dio _dio;
  final NotificationService _notifications;

  static const MethodChannel _platformFilesChannel = MethodChannel('com.tclinformatix.nexora/files');

  DownloadManager({required Dio dio, required NotificationService notifications})
      : _dio = dio,
        _notifications = notifications;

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
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'csv':
        return 'text/csv';
      default:
        return null;
    }
  }

  Future<String> _saveToAndroidDownloads({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
    String subDir = 'NEXORA',
  }) async {
    final savedRef = await _platformFilesChannel.invokeMethod<String>(
      'saveToDownloads',
      {
        'bytes': Uint8List.fromList(bytes),
        'fileName': fileName,
        'mimeType': mimeType,
        'subDir': subDir,
      },
    );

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
    final id = notificationId ?? DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);

    final tempDir = await getTemporaryDirectory();
    final tmpPath = p.join(tempDir.path, fileName);

    await _notifications.showDownloadIndeterminate(
      id: id,
      title: fileName,
    );

    int lastProgressPercent = -1;

    String? savedPath;

    try {
      final res = await _dio.download(
        url,
        tmpPath,
        options: Options(
          headers: headers,
          responseType: ResponseType.bytes,
          extra: const {
            'requiresAuth': true,
          },
        ),
        onReceiveProgress: (received, total) async {
          onProgress?.call(received, total);

          if (total <= 0) {
            await _notifications.showDownloadIndeterminate(id: id, title: fileName);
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

      if (res.statusCode == null || res.statusCode! < 200 || res.statusCode! >= 300) {
        throw DioException(
          requestOptions: res.requestOptions,
          response: res,
          error: 'Download failed with status ${res.statusCode}',
          type: DioExceptionType.badResponse,
        );
      }

      final disposition = res.headers.value('content-disposition');
      final resolvedFilename = _filenameFromContentDisposition(disposition) ?? fileName;

      final ext = p.extension(resolvedFilename).replaceFirst('.', '');
      final baseName = p.basenameWithoutExtension(resolvedFilename);
      final mimeTypeString = _mimeTypeStringForExtension(ext) ?? 'application/octet-stream';

      final String savedPathResult;
      if (!kIsWeb && Platform.isAndroid) {
        final bytes = await File(tmpPath).readAsBytes();
        savedPathResult = await _saveToAndroidDownloads(
          bytes: bytes,
          fileName: '$baseName.$ext',
          mimeType: mimeTypeString,
          subDir: 'NEXORA',
        );
      } else if (!kIsWeb && Platform.isIOS) {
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

      return DownloadResult(fileName: resolvedFilename, savedPath: savedPathResult);
    } catch (e) {
      await _notifications.showDownloadFailed(
        id: id,
        title: 'Download failed',
        body: fileName,
      );
      CustomToast.showToast('Download failed${savedPath != null ? ' for:\n$fileName.${savedPath.split('.').last}' : ':\n$e'}', type: ToastType.error);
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
