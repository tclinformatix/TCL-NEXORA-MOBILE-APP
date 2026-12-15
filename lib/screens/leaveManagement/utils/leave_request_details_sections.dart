import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'employee_leave_document_tile.dart';
import 'employee_leave_management_utils.dart';
import '../../../utils/date_formats.dart';
/// The read-only body of a leave request's details page: status, employee,
/// leave policy, reason, supporting documents and audit cards. Shared by
/// Employee Leave Management and My Leave Requests, whose detail responses only
/// differ in the approvers' decision flags (the requester's carry none). The
/// approval chain is not part of this body: each page opens it as a modal from
/// its app bar.
///
/// Owns the "opening / downloading document" busy state so the two screens
/// only have to supply the parsed [details].
class LeaveRequestDetailsSections extends StatefulWidget {
  final EmployeeLeaveRequestDetailModel details;

  const LeaveRequestDetailsSections({super.key, required this.details});

  @override
  State<LeaveRequestDetailsSections> createState() =>
      _LeaveRequestDetailsSectionsState();
}

class _LeaveRequestDetailsSectionsState
    extends State<LeaveRequestDetailsSections> {
  final Set<int> _openingDocumentIds = {};
  final Set<int> _downloadingDocumentIds = {};

  Future<void> _viewDocument(EmployeeLeaveDocumentModel document) async {
    if (_openingDocumentIds.contains(document.id)) return;
    setState(() => _openingDocumentIds.add(document.id));
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.documentUrl,
        fileName: document.fileName,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        CustomToast.showToast('Requested Document not found in server', type: ToastType.error);
      }
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingDocumentIds.remove(document.id));
    }
  }

  Future<void> _downloadDocument(EmployeeLeaveDocumentModel document) async {
    if (_downloadingDocumentIds.contains(document.id)) return;
    setState(() => _downloadingDocumentIds.add(document.id));
    try {
      await context.read<DownloadManager>().downloadFileToDownloads(
        url: document.documentUrl,
        fileName: document.fileName,
      );
      CustomToast.showToast(
        '${document.fileName} downloaded successfully',
        type: ToastType.success,
      );
    } catch (_) {
      // DownloadManager reports the failure and updates the system notification.
    } finally {
      if (mounted) setState(() => _downloadingDocumentIds.remove(document.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _statusCard(details),
        _employeeCard(details),
        _leavePolicyCard(context, details),
        _reasonCard(context, details),
        _documentsCard(context, details),
        _auditCard(details),
      ],
    );
  }

  Widget _statusCard(EmployeeLeaveRequestDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_available_rounded,
      color: employeeLeaveStatusColor(details.status),
      title: details.leavePolicy.leaveType,
      subtitle: employeeLeavePeriod(
        details.leaveStartDate,
        details.leaveEndDate,
      ),
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: employeeLeaveStatusColor(details.status),
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.status,
            color: employeeLeaveStatusColor(details.status),
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Leave Days',
          value: '${details.leaveDays} day${details.leaveDays == 1 ? '' : 's'}',
        ),
      ],
    );
  }

  Widget _employeeCard(EmployeeLeaveRequestDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          iconColor: AppTheme.secondaryColor,
          label: 'Employee ID',
          value: employee.employeeId,
        ),
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: AppTheme.secondaryColor,
          label: 'Name',
          value: employee.fullName.isEmpty ? 'N/A' : employee.fullName,
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          iconColor: AppTheme.secondaryColor,
          label: 'Designation',
          value: employee.designation.isEmpty ? 'N/A' : employee.designation,
        ),
        InfoRow(
          icon: Icons.groups_2_outlined,
          iconColor: AppTheme.secondaryColor,
          label: 'Department',
          value: employee.department.isEmpty ? 'N/A' : employee.department,
        ),
      ],
    );
  }

  Widget _leavePolicyCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    final policy = details.leavePolicy;
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: Colors.teal,
      title: 'Leave Policy',
      rows: [
        InfoRow(
          icon: Icons.label_outline_rounded,
          iconColor: Colors.teal,
          label: 'Leave Type',
          value: policy.leaveType,
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          iconColor: Colors.teal,
          label: 'Days / Year',
          value: policy.leaveDaysPerYear.toString(),
        ),
        InfoRow(
          icon: Icons.beach_access_outlined,
          iconColor: Colors.teal,
          label: 'Include Holidays',
          valueWidget: _boolChip(policy.includeHolidays),
        ),
        InfoRow(
          icon: Icons.star_outline_rounded,
          iconColor: Colors.teal,
          label: 'Special Leave',
          valueWidget: _boolChip(policy.isSpecialLeave),
        ),
        InfoRow(
          icon: Icons.attach_file_rounded,
          iconColor: Colors.teal,
          label: 'Document Upload Allowed',
          valueWidget: _boolChip(policy.allowDocumentUpload),
        ),
        if (policy.termsAndConditions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Terms & Conditions',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedAlignment: Alignment.centerLeft,
              children: [
                Text(
                  policy.termsAndConditions,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _boolChip(bool value) {
    return GenericChip(
      label: value ? 'Yes' : 'No',
      color: value ? Colors.green : Colors.grey,
    );
  }

  Widget _reasonCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.indigo,
      title: 'Reason for Leave',
      rows: [
        Text(
          details.leaveReason.isEmpty ? 'N/A' : details.leaveReason,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _documentsCard(
    BuildContext context,
    EmployeeLeaveRequestDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.folder_outlined,
      color: Colors.brown,
      title: 'Supporting Documents',
      rows: [
        if (details.documents.isEmpty)
          Text(
            'No documents attached',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final document in details.documents)
            EmployeeLeaveDocumentTile(
              fileName: document.fileName,
              extension: employeeLeaveFileExtension(document.fileName),
              subtitle: document.uploadedAt == null
                  ? null
                  : 'Uploaded ${dateFormat('dd MMM yyyy').format(document.uploadedAt!.toLocal())}',
              trailingBadge: GenericChip(
                label: 'Attached',
                color: Colors.blue,
                fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              ),
              networkImageUrl: document.documentUrl,
              onView: () => _viewDocument(document),
              onDownload: () => _downloadDocument(document),
              isOpening: _openingDocumentIds.contains(document.id),
              isDownloading: _downloadingDocumentIds.contains(document.id),
            ),
      ],
    );
  }

  Widget _auditCard(EmployeeLeaveRequestDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_outlined,
          iconColor: Colors.blueGrey,
          label: 'Created By',
          value: details.createdBy.fullName.isEmpty
              ? 'N/A'
              : details.createdBy.fullName,
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          iconColor: Colors.blueGrey,
          label: 'Created At',
          value: formatEmployeeLeaveDateTime(details.createdAt),
        ),
      ],
    );
  }
}
