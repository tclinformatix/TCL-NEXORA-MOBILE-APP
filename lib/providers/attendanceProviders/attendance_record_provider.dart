import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';

import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

enum AttendanceRecordStatus { initial, loading, loaded, error }



class AttendanceRecordProvider extends ChangeNotifier {
  final AttendanceRecordRepository _attendanceRecordRepository;
  final DownloadManager _downloadManager;

  AttendanceRecordProvider({
    required AttendanceRecordRepository attendanceRecordRepository,
    required DownloadManager downloadManager,
  })  : _attendanceRecordRepository = attendanceRecordRepository,
        _downloadManager = downloadManager;

  int? _attendanceReportCompanyId;
  String? _attendanceReportEmployeeId;
  DateTime? _attendanceReportDate;
  DateTime? _attendanceReportDateFrom;
  DateTime? _attendanceReportDateTo;

  AttendanceRecordStatus _attendanceReportStatus = AttendanceRecordStatus.initial;


  int? get attendanceReportCompanyId => _attendanceReportCompanyId;
  String? get attendanceReportEmployeeId => _attendanceReportEmployeeId;
  DateTime? get attendanceReportDate => _attendanceReportDate;
  DateTime? get attendanceReportDateFrom => _attendanceReportDateFrom;
  DateTime? get attendanceReportDateTo => _attendanceReportDateTo;
  AttendanceRecordStatus get attendanceReportStatus => _attendanceReportStatus;


  Future<DownloadResult?> downloadDailyPdf() async {
    final companyId = _attendanceReportCompanyId;
    if (companyId == null) {
      return null;
    }

    _attendanceReportStatus = AttendanceRecordStatus.loading;
    notifyListeners();

    try {
      final url = _attendanceRecordRepository.buildAttendanceReportUrl(
        format: AttendanceRecordFileFormat.pdf,
        companyId: companyId,
        employeeId: _attendanceReportEmployeeId!,
        attendanceReportDate: DateFormat('yyyy-MM-dd').format(_attendanceReportDate!),
      );

      const filename = 'Attendance Report.pdf';

      final result = await _downloadManager.downloadToDownloads(
        url: url,
        fileName: filename,
        mimeType: MimeType.pdf,
      );

      _attendanceReportStatus = AttendanceRecordStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _attendanceReportStatus = AttendanceRecordStatus.error;
      notifyListeners();
      return null;
    }
    catch (_) {
      _attendanceReportStatus = AttendanceRecordStatus.error;
      notifyListeners();
      return null;
    }

  }
}