import 'package:flutter/material.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';

enum AttendanceRecordStatus { initial, loading, loaded, error }



class AttendanceRecordProvider extends ChangeNotifier {
  final AttendanceRecordRepository _attendanceRecordRepository;

  AttendanceRecordProvider({
    required AttendanceRecordRepository attendanceRecordRepository,
  })  : _attendanceRecordRepository = attendanceRecordRepository;

  int? _attendanceReportCompanyId;
  String? _attendanceReportEmployeeId;
  DateTime? _attendanceReportDate;
  DateTime? _attendanceReportDateFrom;
  DateTime? _attendanceReportDateTo;
  String? _attendanceReportErrorMessage;

  AttendanceRecordStatus _attendanceReportStatus = AttendanceRecordStatus.initial;


  int? get attendanceReportCompanyId => _attendanceReportCompanyId;
  String? get attendanceReportEmployeeId => _attendanceReportEmployeeId;
  DateTime? get attendanceReportDate => _attendanceReportDate;
  DateTime? get attendanceReportDateFrom => _attendanceReportDateFrom;
  DateTime? get attendanceReportDateTo => _attendanceReportDateTo;
  String? get attendanceReportErrorMessage => _attendanceReportErrorMessage;
  AttendanceRecordStatus get attendanceReportStatus => _attendanceReportStatus;

  void setAttendanceReportCompanyId(int? companyId) {
    _attendanceReportCompanyId = companyId;
    notifyListeners();
  }

  void setAttendanceReportEmployeeId(String? employeeId) {
    _attendanceReportEmployeeId = employeeId;
    notifyListeners();
  }

  void setAttendanceReportDate(DateTime? date) {
    _attendanceReportDate = date;
    notifyListeners();
  }

  void setAttendanceReportDateFrom(DateTime? date) {
    _attendanceReportDateFrom = date;
    notifyListeners();
  }

  void setAttendanceReportDateTo(DateTime? date) {
    _attendanceReportDateTo = date;
    notifyListeners();
  }

  Future<DownloadResult?> downloadAttendanceReport(AttendanceRecordType type) async {
    final companyId = _attendanceReportCompanyId;
    final employeeId = _attendanceReportEmployeeId;
    if (companyId == null || employeeId == null) {
      _attendanceReportErrorMessage = 'Company and employee are required';
      notifyListeners();
      return null;
    }

    _attendanceReportStatus = AttendanceRecordStatus.loading;
    notifyListeners();

    try {

      final result = await _attendanceRecordRepository.downloadAttendanceReport(
        type: type,
        companyId: companyId,
        employeeId: employeeId,
        attendanceReportDate: _attendanceReportDate,
        attendanceReportDateFrom: _attendanceReportDateFrom,
        attendanceReportDateTo: _attendanceReportDateTo,
      );

      _attendanceReportStatus = AttendanceRecordStatus.loaded;
      notifyListeners();
      CustomToast.showToast("Download Successful:\n${result?.fileName}");
      return result;
    } on ApiException catch (e) {
      _attendanceReportStatus = AttendanceRecordStatus.error;
      _attendanceReportErrorMessage = e.message ?? 'Download failed';
      notifyListeners();
      return null;
    }
    catch (_) {
      _attendanceReportStatus = AttendanceRecordStatus.error;
      _attendanceReportErrorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }
}