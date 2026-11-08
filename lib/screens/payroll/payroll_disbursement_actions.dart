import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../widgets/general/show_toast_message.dart';
import 'modals/payroll_disbursement_hold_modals.dart';
import 'modals/payroll_disbursement_pay_modal.dart';

/// Opens the pay form on the whole run: it builds the batch from everybody,
/// not from the page on screen. [initialSelection] are the people already
/// ticked on the To Pay tab (null means everyone payable); [adviceId] opens it
/// on a bank advice letter.
Future<void> openPayrollDisburseSheet(
  BuildContext context, {
  Set<String>? initialSelection,
  int? adviceId,
  bool lockAdvice = false,
}) async {
  final provider = context.read<PayrollDisbursementDetailsProvider>();
  final run = provider.run;
  if (run == null) return;
  final roster = await provider.loadRoster();
  if (roster == null || !context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    enableDrag: false,
    builder: (_) => PayrollDisbursementPayModal(
      companyId: run.company,
      roster: roster,
      initialSelection: initialSelection,
      initialAdviceId: adviceId,
      lockAdvice: lockAdvice,
    ),
  );
}

/// Asks why, then holds the salaries ticked on the To Pay tab. The ticked
/// people stay ticked if the server refuses.
Future<void> openPayrollHoldSheet(BuildContext context) async {
  final provider = context.read<PayrollDisbursementDetailsProvider>();
  if (provider.selectedRows.isEmpty) return;
  await provider.ensureHoldCategories();
  if (!context.mounted) return;

  final request = await showModalBottomSheet<PayrollHoldRequest>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => PayrollHoldSalarySheet(
      rows: provider.selectedRows,
      categories: provider.holdCategories,
    ),
  );
  if (request == null) return;
  await provider.holdSelected(
    category: request.category,
    reason: request.reason,
  );
}

/// The Payroll Run and bank advice screens are not in the app yet; anything
/// that would open one says so instead of doing nothing.
void showPayrollNavigationPlaceholder(String destination) {
  CustomToast.showToast(
    '$destination is not available in the app yet.',
    type: ToastType.info,
  );
}
