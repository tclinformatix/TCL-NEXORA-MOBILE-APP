import '../../../models/payroll/payroll_disbursement_models.dart';

/// Pure helpers for choosing cheque pages (leaves) in the pay form.
///
/// A consolidated cheque is written on one page; a per-employee run needs one
/// page per cheque payee. Pages open on the book's next free ones — what ERP
/// would have used anyway — and the user may swap them. Kept out of the widget
/// so the rules can be tested without rendering it.

/// The first [count] free pages, as ids.
List<String> payrollDefaultLeafIds(List<PayrollChequeLeaf> leaves, int count) =>
    [for (final leaf in leaves.take(count < 0 ? 0 : count)) leaf.id];

/// `{employeeId: leafId}` — pages handed out in batch order, so the lowest
/// chosen page (by the book's page order, [pageOrder]) goes to the first cheque
/// payee. Anyone beyond the pages chosen gets none.
Map<String, String> payrollAssignLeaves(
  Iterable<PayrollDisbursementRecord> employees,
  List<String> leafIds, {
  List<String>? pageOrder,
}) {
  final order = pageOrder == null
      ? null
      : {for (final (i, id) in pageOrder.indexed) id: i};
  final sorted = [...leafIds];
  if (order != null) {
    sorted.sort((a, b) => (order[a] ?? 0).compareTo(order[b] ?? 0));
  }
  final result = <String, String>{};
  for (final (i, employee) in employees.indexed) {
    if (i < sorted.length) result[employee.employeeId] = sorted[i];
  }
  return result;
}

/// Why a per-employee page selection cannot be submitted, or `null`.
String? payrollLeafSelectionError(
  List<String> selectedIds,
  int needed, {
  int? available,
}) {
  if (needed <= 0) return null;
  if (available != null && available < needed) {
    return 'This book has only $available free page(s) but $needed '
        'cheque(s) are needed.';
  }
  if (selectedIds.length != needed) {
    return 'Select exactly $needed cheque page(s) — ${selectedIds.length} '
        'selected.';
  }
  return null;
}

/// Toggles one page, never letting the selection grow past [max].
List<String> payrollToggleLeaf(
  List<String> selectedIds,
  String leafId,
  int? max,
) {
  if (selectedIds.contains(leafId)) {
    return [
      for (final id in selectedIds)
        if (id != leafId) id,
    ];
  }
  if (max != null && selectedIds.length >= max) return selectedIds;
  return [...selectedIds, leafId];
}
