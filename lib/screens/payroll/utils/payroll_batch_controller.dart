import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../salaryAdvance/utils/salary_advance_payment_section.dart';
import 'payroll_cheque_leaves.dart';
import 'payroll_disbursement_utils.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The steps of the pay form, in the order the decisions actually get made.
enum PayrollBatchStep { employees, amounts, payment, exceptions, review }

extension PayrollBatchStepX on PayrollBatchStep {
  String get label => switch (this) {
    PayrollBatchStep.employees => 'Employees',
    PayrollBatchStep.amounts => 'Amounts',
    PayrollBatchStep.payment => 'Payment',
    PayrollBatchStep.exceptions => 'Exceptions',
    PayrollBatchStep.review => 'Review',
  };

  IconData get icon => switch (this) {
    PayrollBatchStep.employees => Icons.groups_2_outlined,
    PayrollBatchStep.amounts => Icons.pie_chart_outline_rounded,
    PayrollBatchStep.payment => Icons.payments_outlined,
    PayrollBatchStep.exceptions => Icons.person_pin_outlined,
    PayrollBatchStep.review => Icons.fact_check_outlined,
  };
}

/// Where the batch comes from: whoever is ticked, or a bank advice letter.
enum PayrollBatchSource { select, advice }

/// Which part of the employee list is shown.
enum PayrollBatchListView { selected, available, all }

/// Cheque scope for a batch: one cheque for everybody, or one each.
const String payrollChequeConsolidated = 'CONSOLIDATED';
const String payrollChequePerEmployee = 'PER_EMPLOYEE';

/// One person paid differently from the rest of the batch.
class PayrollPaymentException {
  SalaryAdvancePaymentMethod method;
  String? bankAccountId;
  String? cashAccountId;
  String accountLabel;

  PayrollPaymentException({
    required this.method,
    this.bankAccountId,
    this.cashAccountId,
    this.accountLabel = '',
  });
}

/// The book the cheque exceptions are written from — one cheque each.
class PayrollExceptionCheque {
  String? chequeBookId;
  String? bankAccountId;
  DateTime? chequeDate;
  bool isPostDated = false;

  /// The pages chosen, one per exception cheque, and `{pageId: pageNumber}` in
  /// the book's page order (display, and the order pages are handed out in).
  List<String> leafIds = [];
  Map<String, String> leafLabels = {};
}

/// One row of the Review step's "Cheque pages" table.
typedef PayrollChequePageRow = ({
  String key,
  String who,
  String tag,
  String page,
});

/// The batch as it stood before a letter was attached, so detaching it puts
/// the form back exactly as the user left it.
typedef _BatchSnapshot = ({
  Set<String> selectedIds,
  Map<String, String> amounts,
  String adviceRef,
});

/// Everything the pay form is deciding, and what follows from it.
///
/// A plain notifier rather than state spread over the form's widgets, because
/// the arithmetic here is what the server will check: who is in the batch, what
/// each is paid now (their whole balance unless a smaller sum is typed), how
/// each is paid, and what is missing before it can be sent. The widgets render
/// this and call its setters; [buildPayload] is the request body.
///
/// **Why a review step at all.** This posts a voucher and moves real money, and
/// once the records are marked paid the only way back is a full reversal. The
/// totals shown are computed from the same selection that is submitted, so what
/// is confirmed is what happens.
class PayrollBatchController extends SafeChangeNotifier {
  final int companyId;

  /// Everyone on the run (the form builds the batch from the whole run, not
  /// from the page that was on screen).
  final List<PayrollDisbursementRecord> roster;

  /// The letters a batch can be tied to: issued ones, and drafts (the batch
  /// that pays a draft issues it, in the same transaction). A disbursed letter
  /// is already settled and a cancelled one was never sent.
  List<PayrollBankAdvice> payableAdvices;

  /// The company said whether a disburser may change the method and account.
  final bool allowOverride;

  /// Offer the Amounts step; off pays everyone their whole balance.
  final bool allowPartial;

  /// Who is paid was decided before the form opened (emergency requests ticked
  /// on their list), so there is no Employees step.
  final bool lockSelection;

  final PayrollDisbursementSettingsModel? settings;

  PayrollBatchController({
    required this.companyId,
    required this.roster,
    this.payableAdvices = const [],
    this.settings,
    this.allowPartial = true,
    this.lockSelection = false,
    Set<String>? initialSelection,
    int? initialAdviceId,
    Map<String, String>? initialAmounts,
  }) : allowOverride = settings?.allowMethodOverride ?? true {
    // PER_EMPLOYEE is a real setting meaning "no batch-wide method", but it is
    // not a method the picker can show, so the form opens on BANK and says so.
    final configured = settings?.defaultPaymentMethod;
    method = switch (configured) {
      'CASH' => SalaryAdvancePaymentMethod.cash,
      'CHEQUE' => SalaryAdvancePaymentMethod.cheque,
      _ => SalaryAdvancePaymentMethod.bank,
    };
    final bank = settings?.defaultErpBankAccountId ?? '';
    final cash = settings?.defaultCashAccountId ?? '';
    bankAccountId = bank.isEmpty ? null : bank;
    cashAccountId = cash.isEmpty ? null : cash;

    listView = initialSelection != null && initialSelection.isNotEmpty
        ? PayrollBatchListView.selected
        : PayrollBatchListView.all;
    for (final row in roster) {
      final wanted = initialSelection == null
          ? true
          : initialSelection.contains(row.employeeId);
      if (row.isPayable && wanted) selectedIds.add(row.employeeId);
    }
    amounts.addAll(initialAmounts ?? const {});
    if (initialAdviceId != null) {
      sourceMode = PayrollBatchSource.advice;
      adviceId = initialAdviceId;
      for (final advice in payableAdvices) {
        if (advice.id == initialAdviceId) {
          adviceRefController.text = advice.referenceNo;
        }
      }
    }
  }

  // ── Step ──────────────────────────────────────────────────────────────────

  int stepIndex = 0;

  /// Only the steps this batch has decisions for: Exceptions disappears when
  /// overrides are off (a step that cannot do anything is worse than none), and
  /// a payment against an advice pays exactly what the letter says.
  List<PayrollBatchStep> get steps => [
    if (!lockSelection) PayrollBatchStep.employees,
    if (allowPartial && sourceMode != PayrollBatchSource.advice)
      PayrollBatchStep.amounts,
    PayrollBatchStep.payment,
    if (allowOverride) PayrollBatchStep.exceptions,
    PayrollBatchStep.review,
  ];

  PayrollBatchStep get step => steps[stepIndex.clamp(0, steps.length - 1)];
  bool get isLastStep => stepIndex >= steps.length - 1;

  void next() {
    if (isLastStep) return;
    stepIndex++;
    notifyListeners();
  }

  void back() {
    if (stepIndex == 0) return;
    stepIndex--;
    notifyListeners();
  }

  /// Backwards only: stepping forward past a decision leaves it on a default
  /// nobody looked at, which for "which account does this leave from" is not a
  /// default anyone should get by accident.
  void goBackTo(int index) {
    if (index >= stepIndex || index < 0) return;
    stepIndex = index;
    notifyListeners();
  }

  // ── Source: choose people, or pay a letter ────────────────────────────────

  PayrollBatchSource sourceMode = PayrollBatchSource.select;
  int? adviceId;
  bool adviceLoading = false;
  List<PayrollBankAdviceLine> _adviceLines = const [];
  final adviceRefController = TextEditingController();

  PayrollBankAdvice? get selectedAdvice {
    for (final a in payableAdvices) {
      if (a.id == adviceId) return a;
    }
    return null;
  }

  /// Part-payments typed before a letter took over the batch. They are kept and
  /// come back if the letter is removed.
  int get keptPartPaymentCount => sourceMode == PayrollBatchSource.advice
      ? (_snapshot?.amounts.length ?? 0)
      : 0;

  /// A draft attached to the batch is issued by the batch that pays it.
  bool get attachedIsDraft =>
      sourceMode == PayrollBatchSource.advice &&
      selectedAdvice?.isDraft == true;

  _BatchSnapshot? _snapshot;

  /// Keeps what the user built before a letter took over the batch. Only taken
  /// on the way *into* advice mode: attaching a second letter must not
  /// overwrite the batch with the first letter's.
  void _rememberBatch() {
    _snapshot = (
      selectedIds: {...selectedIds},
      amounts: {...amounts},
      adviceRef: adviceRefController.text,
    );
  }

  /// Attaching or detaching a letter adds or drops the Amounts step; stay on
  /// the step the user was on rather than on whatever now has its index.
  void _stayOn(PayrollBatchStep step) {
    final index = steps.indexOf(step);
    stepIndex = index < 0 ? 0 : index;
  }

  /// Switches to advice mode before a letter is picked (the Employees step's
  /// "From a bank advice" chip).
  void enterAdviceMode() {
    if (sourceMode == PayrollBatchSource.advice) return;
    final stay = step;
    _rememberBatch();
    sourceMode = PayrollBatchSource.advice;
    _stayOn(stay);
    notifyListeners();
  }

  /// Ties the batch to a letter: its schedule becomes the batch.
  void attachAdvice(PayrollBankAdvice advice) {
    final stay = step;
    if (sourceMode != PayrollBatchSource.advice) _rememberBatch();
    sourceMode = PayrollBatchSource.advice;
    adviceId = advice.id;
    adviceRefController.text = advice.referenceNo;
    _adviceLines = const [];
    selectedIds.clear();
    _stayOn(stay);
    notifyListeners();
  }

  /// Puts the batch back exactly as it was before a letter was attached. Opened
  /// straight on a letter there is nothing to go back to: everyone payable.
  void detachAdvice() {
    if (sourceMode != PayrollBatchSource.advice) return;
    final stay = step;
    final snapshot = _snapshot;
    sourceMode = PayrollBatchSource.select;
    adviceId = null;
    adviceLoading = false;
    _adviceLines = const [];
    selectedIds.clear();
    if (snapshot == null) {
      selectedIds.addAll(
        roster.where((r) => r.isPayable).map((r) => r.employeeId),
      );
    } else {
      selectedIds.addAll(snapshot.selectedIds);
    }
    amounts
      ..clear()
      ..addAll(snapshot?.amounts ?? const {});
    amountsRevision++;
    adviceRefController.text = snapshot?.adviceRef ?? '';
    _snapshot = null;
    _stayOn(stay);
    notifyListeners();
  }

  void setSourceMode(PayrollBatchSource mode) {
    if (mode == sourceMode) return;
    if (mode == PayrollBatchSource.select) {
      detachAdvice();
    } else {
      enterAdviceMode();
    }
  }

  /// Picks the letter from the dropdown. `null` clears it, leaving advice mode
  /// on with nobody ticked.
  void setAdvice(int? id) {
    final advice = payableAdvices.where((a) => a.id == id).firstOrNull;
    if (advice != null) {
      attachAdvice(advice);
      return;
    }
    adviceId = id;
    adviceRefController.text = '';
    _adviceLines = const [];
    selectedIds.clear();
    notifyListeners();
  }

  /// The letter list changed under the form — one was just raised from here.
  void setPayableAdvices(List<PayrollBankAdvice> advices) {
    payableAdvices = advices;
    notifyListeners();
  }

  void setAdviceLoading(bool value) {
    adviceLoading = value;
    notifyListeners();
  }

  /// The lines arrive: the letter *is* the batch. Anyone on it already paid —
  /// or whose line has already gone out under this letter — is left unticked
  /// rather than dropped, so finishing a part-paid advice still shows what the
  /// letter covers.
  void setAdviceLines(List<PayrollBankAdviceLine> lines) {
    _adviceLines = lines;
    adviceLoading = false;
    selectedIds
      ..clear()
      ..addAll(adviceRows.where((r) => r.isPayable).map((r) => r.employeeId));
    notifyListeners();
  }

  /// What the letter pays this person *now*: what is left on their line once
  /// earlier batches under the same letter are counted, so a letter split
  /// across batches pays each line once in total.
  double? adviceAmountOf(PayrollDisbursementRecord row) {
    if (sourceMode != PayrollBatchSource.advice) return null;
    for (final line in _adviceLines) {
      if (line.employeeId == row.employeeId) return line.payableAmount;
    }
    return null;
  }

  /// Lines on the letter with nothing left to pay under it.
  Set<String> get adviceSettledIds => {
    for (final line in _adviceLines)
      if (line.isSettled) line.employeeId,
  };

  /// Lines that pay part of what is still owed — the rest stays outstanding
  /// for a later batch.
  int get partLineCount {
    if (sourceMode != PayrollBatchSource.advice) return 0;
    final owed = {
      for (final row in adviceRows) row.employeeId: payrollOwed(row),
    };
    var count = 0;
    for (final line in _adviceLines) {
      if (line.isSettled) continue;
      final due = owed[line.employeeId];
      if (due != null && line.payableAmount < due - 0.001) count++;
    }
    return count;
  }

  /// In advice mode the rows are the letter's lines, enriched from the roster
  /// for what a document snapshot cannot know: whether they have since been
  /// paid, and what they are owed now. Built from the letter rather than
  /// filtered out of the roster so nobody on it is dropped.
  List<PayrollDisbursementRecord> get adviceRows {
    final known = {for (final r in roster) r.employeeId: r};
    return [
      for (final line in _adviceLines)
        () {
          final match = known[line.employeeId];
          return PayrollDisbursementRecord(
            id: match?.id ?? 0,
            employeeId: line.employeeId,
            employeeFullName: line.employeeName.isNotEmpty
                ? line.employeeName
                : (match?.employeeFullName ?? line.employeeId),
            // A line already paid under this letter pays nothing more, so it is
            // shown as paid and cannot be ticked — the server refuses it too.
            isPaid: (match?.isPaid ?? false) || line.isSettled,
            onHold: match?.onHold ?? false,
            netSalary: match?.netSalary ?? line.amount,
            amountPaid: match?.amountPaid ?? 0,
            outstanding: match?.outstanding ?? match?.netSalary ?? line.amount,
            locationName: match?.locationName.isNotEmpty == true
                ? match!.locationName
                : (line.projectCode.isNotEmpty
                      ? line.projectCode
                      : 'Unassigned'),
            preferredMethod: match?.preferredMethod ?? '',
            lastPaymentMethod: match?.lastPaymentMethod ?? '',
          );
        }(),
    ];
  }

  List<PayrollDisbursementRecord> get rows =>
      sourceMode == PayrollBatchSource.advice ? adviceRows : roster;

  // ── Who is in the batch ───────────────────────────────────────────────────

  final Set<String> selectedIds = {};
  String search = '';
  String locationFilter = '';
  PayrollBatchListView listView = PayrollBatchListView.all;

  List<PayrollDisbursementRecord> get payable =>
      rows.where((r) => r.isPayable).toList(growable: false);

  /// Locations among the rows with how many people each has, by name.
  List<MapEntry<String, int>> get locations {
    final counts = <String, int>{};
    for (final r in rows) {
      counts[r.locationName] = (counts[r.locationName] ?? 0) + 1;
    }
    return counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  /// The rows the search and location filter let through.
  List<PayrollDisbursementRecord> get visible {
    final needle = search.trim().toLowerCase();
    return rows
        .where((r) {
          if (locationFilter.isNotEmpty && r.locationName != locationFilter) {
            return false;
          }
          if (needle.isEmpty) return true;
          return r.employeeFullName.toLowerCase().contains(needle) ||
              r.employeeId.toLowerCase().contains(needle) ||
              r.locationName.toLowerCase().contains(needle);
        })
        .toList(growable: false);
  }

  List<PayrollDisbursementRecord> get visiblePayable =>
      visible.where((r) => r.isPayable).toList(growable: false);

  Map<PayrollBatchListView, int> get listCounts => {
    PayrollBatchListView.selected: visible
        .where((r) => selectedIds.contains(r.employeeId))
        .length,
    PayrollBatchListView.available: visiblePayable
        .where((r) => !selectedIds.contains(r.employeeId))
        .length,
    PayrollBatchListView.all: visible.length,
  };

  List<PayrollDisbursementRecord> get listed => switch (listView) {
    PayrollBatchListView.selected =>
      visible.where((r) => selectedIds.contains(r.employeeId)).toList(),
    PayrollBatchListView.available =>
      visiblePayable.where((r) => !selectedIds.contains(r.employeeId)).toList(),
    PayrollBatchListView.all => visible,
  };

  /// The people being paid: ticked, and still payable.
  List<PayrollDisbursementRecord> get selected => payable
      .where((r) => selectedIds.contains(r.employeeId))
      .toList(growable: false);

  void setSearch(String value) {
    search = value;
    notifyListeners();
  }

  void setLocationFilter(String value) {
    locationFilter = value;
    notifyListeners();
  }

  void setListView(PayrollBatchListView value) {
    listView = value;
    notifyListeners();
  }

  void toggle(PayrollDisbursementRecord row) {
    if (!row.isPayable) return;
    if (!selectedIds.add(row.employeeId)) selectedIds.remove(row.employeeId);
    notifyListeners();
  }

  /// Ticks (or unticks) everyone payable the current filter shows.
  void toggleVisible(bool checked) {
    for (final row in visiblePayable) {
      if (checked) {
        selectedIds.add(row.employeeId);
      } else {
        selectedIds.remove(row.employeeId);
      }
    }
    notifyListeners();
  }

  // ── Amounts ───────────────────────────────────────────────────────────────

  /// `{employeeId: '12500.00'}` — only for people paid part of what they owe.
  /// Absent means their whole balance, which is also what is sent for them.
  final Map<String, String> amounts = {};

  /// Fired when the amounts are replaced wholesale, so the Amounts step's text
  /// fields can follow.
  int amountsRevision = 0;

  void setAmount(String employeeId, String value) {
    if (value.isEmpty) {
      amounts.remove(employeeId);
    } else {
      amounts[employeeId] = value;
    }
    notifyListeners();
  }

  void applyPercent(double percent) {
    if (!(percent > 0 && percent <= 100)) return;
    for (final row in selected) {
      final owed = payrollOwed(row);
      if (owed > 0) {
        amounts[row.employeeId] = payrollPercentOf(owed, percent);
      } else {
        amounts.remove(row.employeeId);
      }
    }
    amountsRevision++;
    notifyListeners();
  }

  void applyFixed(double fixed) {
    if (!(fixed > 0)) return;
    for (final row in selected) {
      final owed = payrollOwed(row);
      if (owed > 0) {
        amounts[row.employeeId] = payrollFixedUpTo(owed, fixed);
      } else {
        amounts.remove(row.employeeId);
      }
    }
    amountsRevision++;
    notifyListeners();
  }

  void payEveryoneInFull() {
    amounts.clear();
    amountsRevision++;
    notifyListeners();
  }

  /// What a person is paid by *this* batch: the letter's line in advice mode,
  /// the typed part-payment where there is a valid one, otherwise everything
  /// still owed.
  double payAmountOf(PayrollDisbursementRecord row) {
    final advice = adviceAmountOf(row);
    if (advice != null) return advice;
    final typed = amounts[row.employeeId];
    if (typed != null &&
        typed.isNotEmpty &&
        payrollAmountError(typed, payrollOwed(row)) == null) {
      return double.parse(typed);
    }
    return payrollOwed(row);
  }

  double get selectedTotal =>
      selected.fold(0, (sum, row) => sum + payAmountOf(row));

  List<PayrollDisbursementRecord> get partialRows => selected
      .where((row) => payAmountOf(row) < payrollOwed(row) - 0.001)
      .toList(growable: false);

  Map<String, String> get amountErrors {
    if (sourceMode == PayrollBatchSource.advice) return const {};
    final errors = <String, String>{};
    for (final row in selected) {
      final message = payrollAmountError(
        amounts[row.employeeId] ?? '',
        payrollOwed(row),
      );
      if (message != null) errors[row.employeeId] = message;
    }
    return errors;
  }

  /// Lines asking for more than is now owed — part of the salary was paid
  /// another way since the letter was written. The server refuses the batch,
  /// so it is blocked here first.
  List<PayrollDisbursementRecord> get staleLines => selected
      .where((row) {
        final advice = adviceAmountOf(row);
        return advice != null && advice > payrollOwed(row) + 0.001;
      })
      .toList(growable: false);

  // ── Payment ───────────────────────────────────────────────────────────────

  DateTime paymentDate = DateTime.now();
  SalaryAdvancePaymentMethod method = SalaryAdvancePaymentMethod.bank;
  String? bankAccountId;
  String? cashAccountId;
  String? chequeBookId;
  String chequeMode = payrollChequeConsolidated;
  DateTime? chequeDate;
  bool isPostDated = false;
  final payeeNameController = TextEditingController();

  /// The page a single consolidated cheque is written on.
  String? chequeLeafId;

  /// One page per cheque for a per-employee run, and `{pageId: pageNumber}` in
  /// the book's page order (display, and the order pages are handed out in).
  List<String> chequeLeafIds = [];
  Map<String, String> chequeLeafLabels = {};

  void setPaymentDate(DateTime date) {
    paymentDate = date;
    notifyListeners();
  }

  void setMethod(SalaryAdvancePaymentMethod value) {
    if (value == method) return;
    method = value;
    // A cheque book belongs to the account it was picked for, and a stale one
    // on a cash payment posts successfully and is wrong.
    chequeBookId = null;
    _clearChequeLeaves();
    notifyListeners();
  }

  void setBankAccount(String? id) {
    bankAccountId = id;
    chequeBookId = null;
    _clearChequeLeaves();
    notifyListeners();
  }

  /// Pages belong to a book; another book's are meaningless here.
  void _clearChequeLeaves() {
    chequeLeafId = null;
    chequeLeafIds = [];
    chequeLeafLabels = {};
  }

  void setCashAccount(String? id) {
    cashAccountId = id;
    notifyListeners();
  }

  /// The book decides the account the cheques are drawn on.
  void setChequeBook(String? id, {String? bankAccountOfBook}) {
    chequeBookId = id;
    _clearChequeLeaves();
    if (bankAccountOfBook != null && bankAccountOfBook.isNotEmpty) {
      bankAccountId = bankAccountOfBook;
    }
    notifyListeners();
  }

  /// The page chosen for a single consolidated cheque. [labels] is
  /// `{pageId: pageNumber}` for the whole book, for the Review step.
  void setChequeLeaf(String? id, Map<String, String> labels) {
    chequeLeafId = id;
    chequeLeafLabels = labels;
    notifyListeners();
  }

  /// The pages chosen for a per-employee run — one per cheque.
  void setChequeLeaves(List<String> ids, Map<String, String> labels) {
    chequeLeafIds = ids;
    chequeLeafLabels = labels;
    notifyListeners();
  }

  void setChequeMode(String value) {
    chequeMode = value;
    // Made out to each employee, so a single payee cannot apply.
    if (value == payrollChequePerEmployee) payeeNameController.clear();
    notifyListeners();
  }

  void setChequeDate(DateTime date) {
    chequeDate = date;
    notifyListeners();
  }

  void setPostDated(bool value) {
    isPostDated = value;
    notifyListeners();
  }

  // ── Exceptions ────────────────────────────────────────────────────────────

  final Map<String, PayrollPaymentException> overrides = {};
  final PayrollExceptionCheque exceptionCheque = PayrollExceptionCheque();

  bool isException(PayrollDisbursementRecord row) =>
      overrides.containsKey(row.employeeId);

  /// Selected people not yet an exception: who can still be added.
  List<PayrollDisbursementRecord> get exceptionCandidates =>
      selected.where((r) => !isException(r)).toList(growable: false);

  /// Only the exceptions still in the batch. Unticking somebody keeps their
  /// exception in state (ticking them again brings it back) but it is never
  /// submitted for a person who is not being paid, which the server refuses.
  List<MapEntry<PayrollDisbursementRecord, PayrollPaymentException>>
  get exceptionRows => [
    for (final row in selected)
      if (overrides[row.employeeId] != null)
        MapEntry(row, overrides[row.employeeId]!),
  ];

  /// Opens on a method other than the batch's: an exception paid the same way
  /// as everyone else is not an exception.
  void addException(PayrollDisbursementRecord row) {
    final other = SalaryAdvancePaymentMethod.values.firstWhere(
      (m) => m != method,
      orElse: () => SalaryAdvancePaymentMethod.bank,
    );
    overrides[row.employeeId] = PayrollPaymentException(method: other);
    notifyListeners();
  }

  void removeException(PayrollDisbursementRecord row) {
    overrides.remove(row.employeeId);
    notifyListeners();
  }

  void setExceptionMethod(
    PayrollDisbursementRecord row,
    SalaryAdvancePaymentMethod value,
  ) {
    final override = overrides[row.employeeId];
    if (override == null) return;
    override
      ..method = value
      ..bankAccountId = null
      ..cashAccountId = null
      ..accountLabel = '';
    notifyListeners();
  }

  void setExceptionAccount(
    PayrollDisbursementRecord row, {
    String? id,
    String label = '',
  }) {
    final override = overrides[row.employeeId];
    if (override == null) return;
    if (override.method == SalaryAdvancePaymentMethod.cash) {
      override.cashAccountId = id;
    } else {
      override.bankAccountId = id;
    }
    override.accountLabel = label;
    notifyListeners();
  }

  void setExceptionChequeBook(String? id, {String? bankAccountOfBook}) {
    exceptionCheque
      ..chequeBookId = id
      ..bankAccountId = (bankAccountOfBook == null || bankAccountOfBook.isEmpty)
          ? null
          : bankAccountOfBook
      ..leafIds = []
      ..leafLabels = {};
    notifyListeners();
  }

  /// The pages chosen for the exception cheques — one each.
  void setExceptionChequeLeaves(List<String> ids, Map<String, String> labels) {
    exceptionCheque
      ..leafIds = ids
      ..leafLabels = labels;
    notifyListeners();
  }

  void setExceptionChequeDate(DateTime date) {
    exceptionCheque.chequeDate = date;
    notifyListeners();
  }

  void setExceptionPostDated(bool value) {
    exceptionCheque.isPostDated = value;
    notifyListeners();
  }

  // ── What the batch adds up to ─────────────────────────────────────────────

  SalaryAdvancePaymentMethod? _methodEnum(String value) {
    for (final m in SalaryAdvancePaymentMethod.values) {
      if (m.apiValue == value.toUpperCase()) return m;
    }
    return null;
  }

  /// How one person is paid: their exception, else the batch's method.
  SalaryAdvancePaymentMethod methodOf(PayrollDisbursementRecord row) =>
      overrides[row.employeeId]?.method ?? method;

  /// `(method, count, total)` per method used, in the form's order.
  List<({SalaryAdvancePaymentMethod method, int count, double total})>
  get byMethod {
    final groups = <SalaryAdvancePaymentMethod, (int, double)>{};
    for (final row in selected) {
      final key = methodOf(row);
      final (count, total) = groups[key] ?? (0, 0.0);
      groups[key] = (count + 1, total + payAmountOf(row));
    }
    return [
      for (final m in SalaryAdvancePaymentMethod.values)
        if (groups[m] != null)
          (method: m, count: groups[m]!.$1, total: groups[m]!.$2),
    ];
  }

  List<({String location, int count, double total})> get byLocation {
    final groups = <String, (int, double)>{};
    for (final row in selected) {
      final key = row.locationName.isEmpty ? 'Unassigned' : row.locationName;
      final (count, total) = groups[key] ?? (0, 0.0);
      groups[key] = (count + 1, total + payAmountOf(row));
    }
    final entries = groups.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return [
      for (final e in entries)
        (location: e.key, count: e.value.$1, total: e.value.$2),
    ];
  }

  /// Batch cheques and exception cheques are written from different books, so
  /// each has its own requirement: a bank batch with one cheque exception needs
  /// the exception book only.
  List<PayrollDisbursementRecord> get batchChequeEmployees => selected
      .where(
        (r) =>
            !isException(r) && methodOf(r) == SalaryAdvancePaymentMethod.cheque,
      )
      .toList(growable: false);

  List<PayrollDisbursementRecord> get exceptionChequeEmployees => selected
      .where(
        (r) =>
            isException(r) && methodOf(r) == SalaryAdvancePaymentMethod.cheque,
      )
      .toList(growable: false);

  int get batchChequeCount => batchChequeEmployees.length;
  int get exceptionChequeCount => exceptionChequeEmployees.length;

  bool get needsChequeBook => batchChequeCount > 0 && chequeBookId == null;
  bool get needsExceptionChequeBook =>
      exceptionChequeCount > 0 && exceptionCheque.chequeBookId == null;

  // ── Cheque pages ──────────────────────────────────────────────────────────
  // Which page of the book each cheque is written on, chosen on the Payment and
  // Exceptions steps. Handed out in batch order, lowest page first.

  bool get batchPerEmployee => chequeMode == payrollChequePerEmployee;

  /// `{employeeId: pageId}` for a per-employee batch; empty for one cheque.
  Map<String, String> get batchLeafAssignments => batchPerEmployee
      ? payrollAssignLeaves(
          batchChequeEmployees,
          chequeLeafIds,
          pageOrder: chequeLeafLabels.keys.toList(growable: false),
        )
      : const {};

  Map<String, String> get exceptionLeafAssignments => payrollAssignLeaves(
    exceptionChequeEmployees,
    exceptionCheque.leafIds,
    pageOrder: exceptionCheque.leafLabels.keys.toList(growable: false),
  );

  /// Why the chosen pages cannot be submitted, or `null`. Each message names
  /// the step to fix it on.
  String? get leafProblem {
    if (batchChequeCount > 0 && chequeBookId != null) {
      if (batchPerEmployee) {
        final problem = payrollLeafSelectionError(
          chequeLeafIds,
          batchChequeCount,
        );
        if (problem != null) return 'Payment step: $problem';
      } else if (chequeLeafId == null) {
        return 'Payment step: choose the cheque page.';
      }
    }
    if (exceptionChequeCount > 0 && exceptionCheque.chequeBookId != null) {
      final problem = payrollLeafSelectionError(
        exceptionCheque.leafIds,
        exceptionChequeCount,
      );
      if (problem != null) return 'Exceptions step: $problem';
    }
    final batchPages = <String>{
      if (batchPerEmployee) ...chequeLeafIds else ?chequeLeafId,
    };
    final clash = exceptionCheque.leafIds.any(batchPages.contains);
    if (batchChequeCount > 0 && exceptionChequeCount > 0 && clash) {
      return 'A batch cheque and an exception cheque are on the same page. '
          'Pick different pages.';
    }
    return null;
  }

  /// Review rows: who is paid on which page.
  List<PayrollChequePageRow> get chequePageRows {
    final rows = <PayrollChequePageRow>[];
    if (batchChequeCount > 0 && !batchPerEmployee && chequeLeafId != null) {
      rows.add((
        key: 'batch',
        who: 'One cheque · $batchChequeCount employee(s)',
        tag: '',
        page: chequeLeafLabels[chequeLeafId] ?? '',
      ));
    }
    void add(
      List<PayrollDisbursementRecord> people,
      Map<String, String> assignments,
      Map<String, String> labels,
      String tag,
    ) {
      for (final person in people) {
        final leafId = assignments[person.employeeId];
        if (leafId == null) continue;
        rows.add((
          key: '$tag-${person.employeeId}',
          who: '${person.employeeId} — ${person.employeeFullName}',
          tag: tag,
          page: labels[leafId] ?? '',
        ));
      }
    }

    if (batchPerEmployee) {
      add(
        batchChequeEmployees,
        batchLeafAssignments,
        chequeLeafLabels,
        'Batch',
      );
    }
    add(
      exceptionChequeEmployees,
      exceptionLeafAssignments,
      exceptionCheque.leafLabels,
      'Exception',
    );
    return rows;
  }

  /// Why the batch cannot be sent yet, or `null` when it can.
  String? get blockingReason {
    if (sourceMode == PayrollBatchSource.advice && adviceId == null) {
      return 'Pick the bank advice this batch pays.';
    }
    if (sourceMode == PayrollBatchSource.advice && adviceLoading) {
      return 'Loading the advice…';
    }
    if (selected.isEmpty) return 'Select at least one employee to disburse.';
    final errors = amountErrors;
    if (errors.isNotEmpty) {
      return '${errors.length} amount(s) cannot be paid — fix them on the '
          'Amounts step.';
    }
    final stale = staleLines;
    if (stale.isNotEmpty) {
      return '${stale.length} line(s) on this advice ask for more than is '
          'still owed. Cancel the advice and raise a new one for what is left.';
    }
    if (_date(paymentDate).compareTo(_date(DateTime.now())) > 0) {
      return 'The payment date cannot be in the future.';
    }
    if (needsChequeBook) {
      return 'This batch pays someone by cheque, so a cheque book is needed '
          'on the Payment step — the cheque number comes off its next free '
          'leaf.';
    }
    if (needsExceptionChequeBook) {
      return '$exceptionChequeCount exception(s) are paid by cheque, so pick '
          'the cheque book they are written from on the Exceptions step.';
    }
    return leafProblem;
  }

  /// `{employeeId: '12500.00'}` for the selected people paid less than they are
  /// owed — what a letter raised from this batch should advise for them. Empty
  /// in advice mode: there the letter already is the batch.
  Map<String, String> get partAmountsForAdvice =>
      sourceMode == PayrollBatchSource.advice
      ? const {}
      : {
          for (final row in partialRows)
            row.employeeId: payAmountOf(row).toStringAsFixed(2),
        };

  /// The employees step can go on once somebody is ticked.
  bool get canContinue => switch (step) {
    PayrollBatchStep.employees => selected.isNotEmpty,
    PayrollBatchStep.amounts => amountErrors.isEmpty,
    _ => true,
  };

  // ── The request ───────────────────────────────────────────────────────────

  String _date(DateTime d) => payrollApiDate(d);

  /// The body of `POST disburse/`. Only the part-payments are named in
  /// `amounts`: everyone else is paid their whole balance, which is what the
  /// server does for anyone not named — so a full batch sends none at all.
  Map<String, dynamic> buildPayload() {
    final partial = sourceMode == PayrollBatchSource.advice
        ? const <String, String>{}
        : {
            for (final row in partialRows)
              row.employeeId: payAmountOf(row).toStringAsFixed(2),
          };
    final payDate = _date(paymentDate);
    final isCash = method == SalaryAdvancePaymentMethod.cash;
    // A cheque is drawn on a bank account; cash names no bank account.
    final bank = isCash ? null : bankAccountId;
    final cash = isCash ? cashAccountId : null;

    return {
      'employee_ids': [for (final row in selected) row.employeeId],
      'payment_date': payDate,
      if (partial.isNotEmpty) 'amounts': partial,
      'disbursement': {
        'method': method.apiValue,
        'erp_bank_account_id': bank,
        'erp_cash_account_id': cash,
        // The id is only ever sent from advice mode, where the batch *is* the
        // letter's schedule — so this form cannot produce the mismatch the
        // server refuses. The reference goes on the voucher narration either
        // way, and is all there is when the letter was written elsewhere.
        'bank_advice_id': sourceMode == PayrollBatchSource.advice
            ? adviceId
            : null,
        'bank_advice_ref': adviceRefController.text.trim(),
        // A draft attached here is issued by this batch, in the same
        // transaction — after the voucher posts, so a refused batch leaves it
        // a draft.
        if (attachedIsDraft) 'issue_bank_advice': true,
        if (batchChequeCount > 0)
          'cheque': {
            'mode': chequeMode,
            'cheque_book_id': chequeBookId,
            'cheque_date': _date(chequeDate ?? paymentDate),
            'payee_name': chequeMode == payrollChequePerEmployee
                ? ''
                : payeeNameController.text.trim(),
            'is_post_dated': isPostDated,
            'erp_cost_center_id': null,
            // The page(s) chosen; absent means the book's next free one. The
            // server refuses a single page for a per-employee run and the
            // reverse, so only the one that fits the mode is sent.
            if (!batchPerEmployee && chequeLeafId != null)
              'cheque_leaf_id': chequeLeafId,
            if (batchPerEmployee && batchLeafAssignments.isNotEmpty)
              'leaf_assignments': batchLeafAssignments,
          },
        if (exceptionChequeCount > 0)
          'exception_cheque': {
            'cheque_book_id': exceptionCheque.chequeBookId,
            'erp_bank_account_id': exceptionCheque.bankAccountId,
            'cheque_date': _date(exceptionCheque.chequeDate ?? paymentDate),
            'is_post_dated': exceptionCheque.isPostDated,
            if (exceptionLeafAssignments.isNotEmpty)
              'leaf_assignments': exceptionLeafAssignments,
          },
        // Only the account that belongs to the method is sent: a cash exception
        // naming a bank account left over from before its method changed would
        // be refused, or worse, quietly carried onto the payslip.
        'overrides': [
          for (final entry in exceptionRows)
            {
              'employee_id': entry.key.employeeId,
              'method': entry.value.method.apiValue,
              'erp_bank_account_id':
                  entry.value.method == SalaryAdvancePaymentMethod.bank
                  ? entry.value.bankAccountId
                  : null,
              'erp_cash_account_id':
                  entry.value.method == SalaryAdvancePaymentMethod.cash
                  ? entry.value.cashAccountId
                  : null,
            },
        ],
      },
    };
  }

  /// A method label for a recorded method value (`BANK`, ...), when known.
  SalaryAdvancePaymentMethod? methodFromValue(String value) =>
      _methodEnum(value);

  @override
  void dispose() {
    adviceRefController.dispose();
    payeeNameController.dispose();
    super.dispose();
  }
}
