import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../providers/attendanceProviders/my_regularization_request_provider.dart';
import '../../../providers/dashboardProviders/workspace_provider.dart';
import '../../../routes/app_navigation.dart';
import '../../../routes/app_routes.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../attendance/my_regularization_request_screen.dart';
import '../../leaveManagement/modals/my_leave_request_form_modal.dart';
import '../modals/workspace_modals.dart';
import '../../../models/dashboards/workspace_models.dart';

/// The self-service forms the workspace opens. They are the modules' own forms,
/// opened with [date] already filled in when the reader tapped a day.

Future<void> openLeaveRequestForm(
  BuildContext context, {
  DateTime? date,
}) async {
  final workspace = context.read<WorkspaceProvider>();
  final companies = await workspace.leaveCompanies();
  if (companies == null || !context.mounted) return;
  if (companies.isEmpty) {
    CustomToast.showToast(
      'No company is available for a leave request.',
      type: ToastType.warning,
    );
    return;
  }
  final result = await showAppSheet<MyLeaveRequestFormResult>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) =>
        MyLeaveRequestFormModal.create(companies: companies, initialDate: date),
  );
  if (result == null) return;
  await workspace.createLeaveRequest(
    leavePolicyId: result.leavePolicyId,
    leaveStartDate: result.leaveStartDate,
    leaveEndDate: result.leaveEndDate,
    leaveReason: result.leaveReason,
    documents: result.newDocuments,
  );
}

Future<void> openRegularizationForm(
  BuildContext context, {
  DateTime? date,
}) async {
  final workspace = context.read<WorkspaceProvider>();
  // The form reads the module's own provider for its companies and the day's
  // attendance.
  final requests = context.read<MyRegularizationRequestProvider>();
  await requests.fetchUtils();
  if (!context.mounted) return;
  if (requests.utilsStatus != DataUiStatus.loaded) {
    CustomToast.showToast(
      requests.utilsError ?? 'Failed to open the form',
      type: ToastType.error,
    );
    return;
  }
  requests.resetCreateAttendance();
  final payload = await showAppSheet<Map<String, dynamic>>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => MyRegularizationCreateModal(initialDate: date),
  );
  requests.resetCreateAttendance();
  if (payload == null) return;
  if (await requests.createRequest(payload)) {
    await workspace.refreshAfterRequest();
  }
}

/// The identity sheet, and on to My Profile if asked.
Future<void> openIdentity(
  BuildContext context,
  WorkspaceEmployee employee,
) async {
  if (await showIdentitySheet(context, employee) == true) {
    AppNavigation.switchTo(AppRoutes.myProfile);
  }
}
