import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/vendor_adjustment_models.dart';

import '../helpers/vendor_adjustment_fixtures.dart';

void main() {
  group('VendorAdjustmentRow', () {
    test('reads what the list shows', () {
      final row = VendorAdjustmentRow.fromJson(adjustmentRowJson());
      expect(row.id, vendorAdjustmentId);
      expect(row.adjustmentNo, 'TCL-VADJ-261215-0001');
      expect(row.supplierId, '31');
      expect(row.supplierName, 'Delta Traders');
      expect(row.date, '2026-12-15');
      expect(row.status, 'DRAFT');
      expect(row.statusLabel, 'Draft');
      expect(row.totalAmount, 1500);
      expect(row.isSystemSuggested, isFalse);
      expect(row.createdAt, isNotNull);
      expect(row.isDraft, isTrue);
    });

    test('knows a system suggestion and a decided one', () {
      final row = VendorAdjustmentRow.fromJson(
        adjustmentRowJson(status: 'POSTED', suggested: true),
      );
      expect(row.isSystemSuggested, isTrue);
      expect(row.isDraft, isFalse);
    });

    test('an empty answer is an empty row', () {
      final row = VendorAdjustmentRow.fromJson(const {});
      expect(row.id, '');
      expect(row.adjustmentNo, '');
      expect(row.totalAmount, 0);
      expect(row.date, isNull);
    });
  });

  group('VendorAdjustmentRecord', () {
    test('reads the adjustment, its lines and its steps', () {
      final record = VendorAdjustmentRecord.fromJson(adjustmentJson());
      expect(record.id, vendorAdjustmentId);
      expect(record.supplierName, 'Delta Traders');
      expect(record.narration, 'Use the advance paid on the PO');
      expect(record.lines, hasLength(2));
      expect(record.steps, hasLength(1));
      final line = record.lines.first;
      expect(line.sequence, 1);
      expect(line.advanceNo, 'ADV-0001');
      expect(line.advanceKind, 'ADVANCE');
      expect(line.billId, '7');
      expect(line.billNo, 'TCL-BILL-261210-0001');
      expect(line.invoiceNo, 'SUP-INV-100');
      expect(line.poNo, 'PO-2026-0041');
      expect(line.amount, 1000);
      expect(line.aitReleased, 50);
      expect(line.apSettled, 950);
      expect(record.steps.single.to, 'DRAFT');
      expect(record.steps.single.note, 'Created');
    });

    test('is the answer itself, or the answer inside `data`', () {
      final plain = VendorAdjustmentRecord.fromJson(adjustmentJson());
      final wrapped = VendorAdjustmentRecord.fromJson({
        'data': adjustmentJson(),
      });
      expect(wrapped.id, plain.id);
      expect(wrapped.lines, hasLength(2));
    });

    test('adds up what the lines used, released and settled', () {
      final record = VendorAdjustmentRecord.fromJson(adjustmentJson());
      expect(record.usedTotal, 1500);
      expect(record.aitTotal, 50);
      expect(record.apTotal, 1450);
    });

    test('rounds the totals to three decimals', () {
      expect(adjustmentRound(0.1 + 0.2), 0.3);
      expect(adjustmentRound(1.00049), 1);
      expect(adjustmentRound(1.0005), 1.001);
    });

    test('what each status allows', () {
      VendorAdjustmentRecord of(String status) =>
          VendorAdjustmentRecord.fromJson(adjustmentJson(status: status));
      expect(of('DRAFT').isDraft, isTrue);
      expect(of('DRAFT').isCancellable, isTrue);
      expect(of('SUBMITTED').isSubmitted, isTrue);
      expect(of('SUBMITTED').isCancellable, isTrue);
      expect(of('APPROVED').isApproved, isTrue);
      expect(of('APPROVED').isCancellable, isTrue);
      expect(of('POSTED').isPosted, isTrue);
      for (final done in ['POSTED', 'REVERSED', 'REJECTED', 'CANCELLED']) {
        expect(of(done).isCancellable, isFalse, reason: done);
      }
    });

    test('has a signatory chain only when the server sends one', () {
      expect(
        VendorAdjustmentRecord.fromJson(adjustmentJson()).hasSignatoryChain,
        isFalse,
      );
      expect(
        VendorAdjustmentRecord.fromJson(
          adjustmentJson(signatories: true),
        ).hasSignatoryChain,
        isTrue,
      );
    });

    test('keeps the voucher and the rejection reason', () {
      final record = VendorAdjustmentRecord.fromJson(
        adjustmentJson(
          status: 'REJECTED',
          journalEntryNo: 'JV-0099',
          rejectionReason: 'Wrong bill',
        ),
      );
      expect(record.journalEntryNo, 'JV-0099');
      expect(record.journalEntryId, '88');
      expect(record.rejectionReason, 'Wrong bill');
    });

    test('an empty answer is an empty record', () {
      final record = VendorAdjustmentRecord.fromJson(const {});
      expect(record.id, '');
      expect(record.lines, isEmpty);
      expect(record.steps, isEmpty);
      expect(record.usedTotal, 0);
      expect(record.hasSignatoryChain, isFalse);
    });
  });

  group('what the form chooses from', () {
    test('an open credit names itself for a dropdown', () {
      final credits = [for (final c in openCreditsJson) OpenCredit.fromJson(c)];
      expect(credits.first.id, '71');
      expect(credits.first.available, 1200);
      expect(
        credits.first.label,
        'ADV-0001 · Advance · PO PO-2026-0041 · available 1,200',
      );
      expect(credits.last.label, 'CR-0007 · AP credit · available 500');
    });

    test('an open credit without a number is named by its id', () {
      expect(
        const OpenCredit(id: '9', available: 2.5).label,
        '9 · Advance · available 2.5',
      );
    });

    test('an open bill names itself for a dropdown', () {
      final bills = [for (final b in openBillsJson) OpenBill.fromJson(b)];
      expect(bills.first.remaining, 1520.5);
      expect(bills.first.onHold, isFalse);
      expect(
        bills.first.label,
        'TCL-BILL-261210-0001 · 2026-12-10 · available 1,520.5',
      );
      expect(bills.last.onHold, isTrue);
      expect(bills.last.available, 0);
    });

    test('an open bill without a number or date', () {
      expect(const OpenBill(id: '4').label, '4 · available 0');
    });

    test('a supplier and a suggestion', () {
      final supplier = AdjustmentSupplier.fromJson(const {
        'id': 31,
        'label': 'Delta Traders',
      });
      expect(supplier.id, '31');
      expect(supplier.label, 'Delta Traders');
      final suggested = SuggestedLine.fromJson(const {
        'advance': 71,
        'vendor_bill': 7,
        'amount': '1000.000',
      });
      expect(suggested.advanceId, '71');
      expect(suggested.billId, '7');
      expect(suggested.amount, 1000);
    });

    test('amounts are written with thousands apart and no trailing zeros', () {
      expect(erpAmountText(1234567.5), '1,234,567.5');
      expect(erpAmountText(1000), '1,000');
      expect(erpAmountText(0), '0');
      expect(erpAmountText(0.125), '0.13');
    });

    test('the credit kinds have their words', () {
      expect(vendorCreditKindLabel(VendorCreditKind.advance), 'Advance');
      expect(vendorCreditKindLabel(VendorCreditKind.apCredit), 'AP credit');
      expect(vendorCreditKindLabel(''), 'Advance');
    });
  });

  group('what is sent', () {
    test('a draft is the body the server takes', () {
      const draft = VendorAdjustmentDraft(
        supplierId: '31',
        date: '2026-12-15',
        narration: 'Note',
        lines: [AdjustmentLineEntry(advanceId: '71', billId: '7', amount: 10)],
      );
      expect(draft.toBody(), {
        'supplier': '31',
        'adjustment_date': '2026-12-15',
        'narration': 'Note',
        'lines': [
          {'advance': '71', 'vendor_bill': '7', 'amount': 10},
        ],
      });
    });

    test('a draft with no narration or lines sends them empty', () {
      const draft = VendorAdjustmentDraft(supplierId: '31', date: '2026-12-15');
      expect(draft.toBody()['narration'], '');
      expect(draft.toBody()['lines'], isEmpty);
    });

    test('the statuses are the web\'s seven', () {
      expect(vendorAdjustmentStatuses.keys, [
        VendorAdjustmentStatus.draft,
        VendorAdjustmentStatus.submitted,
        VendorAdjustmentStatus.approved,
        VendorAdjustmentStatus.posted,
        VendorAdjustmentStatus.reversed,
        VendorAdjustmentStatus.rejected,
        VendorAdjustmentStatus.cancelled,
      ]);
    });
  });
}
