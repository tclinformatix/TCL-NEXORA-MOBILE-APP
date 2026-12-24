import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/vendor_bill_models.dart';

import '../helpers/vendor_bill_fixtures.dart';

VendorBillRecord _record({
  String status = 'DRAFT',
  String invoiceNo = 'SUP-INV-100',
}) => VendorBillRecord.fromJson({
  'data': {...billJson(status: status), 'supplier_invoice_no': invoiceNo},
});

Map<String, BillLineEdit> _same(VendorBillRecord record) => {
  for (final line in record.lines) line.id: BillLineEdit.of(line),
};

Map<String, String> _amounts(VendorBillRecord record) => {
  for (final a in record.adjustments)
    a.id: a.overridden ? billEditable(a.amount) : '',
};

Map<String, dynamic> _edit(
  VendorBillRecord record, {
  String? invoiceNo,
  String? invoiceDate,
  String? receivedDate,
  String exchangeRate = '1',
  String otherCharges = '',
  String? remarks,
  Map<String, BillLineEdit>? lines,
  Map<String, String>? adjustments,
}) => vendorBillEditBody(
  record: record,
  invoiceNo: invoiceNo ?? record.invoiceNo,
  invoiceDate: invoiceDate ?? record.invoiceDate ?? '',
  receivedDate: receivedDate ?? record.invoiceReceivedDate ?? '',
  exchangeRate: exchangeRate,
  otherCharges: otherCharges,
  remarks: remarks ?? record.remarks,
  lines: lines ?? _same(record),
  adjustments: adjustments ?? _amounts(record),
);

void main() {
  group('VendorBillRow', () {
    test('reads what the list shows', () {
      final row = VendorBillRow.fromJson(billRowJson());
      expect(row.id, vendorBillId);
      expect(row.billNo, 'TCL-BILL-261210-0001');
      expect(row.invoiceNo, 'SUP-INV-100');
      expect(row.invoiceDate, '2026-12-10');
      expect(row.status, 'DRAFT');
      expect(row.statusLabel, 'Draft');
      expect(row.matchStatus, 'VARIANCE');
      expect(row.supplierId, '31');
      expect(row.supplierName, 'Delta Traders');
      expect(row.poNo, 'PO-2026-0041');
      expect(row.totalPayable, 1520.5);
      expect(row.createdAt, isNotNull);
      expect(row.isDraft, isTrue);
    });

    test('a posted bill is not a draft', () {
      expect(
        VendorBillRow.fromJson(billRowJson(status: 'POSTED')).isDraft,
        isFalse,
      );
    });

    test('takes an empty answer', () {
      final row = VendorBillRow.fromJson(const {});
      expect(row.id, '');
      expect(row.invoiceDate, isNull);
      expect(row.totalPayable, 0);
      expect(row.isDraft, isFalse);
    });
  });

  group('VendorBillLine', () {
    test('reads the line and its shares of the charges', () {
      final line = VendorBillLine.fromJson(billLineJson());
      expect(line.id, '101');
      expect(line.lineNo, 1);
      expect(line.itemName, 'Steel Rod 12mm');
      expect(line.grnNo, 'GRN-0001');
      expect(line.billedQuantity, 10);
      expect(line.vatAmount, 150);
      expect(line.netAmount, 1120);
      expect(line.matchStatus, 'MATCHED');
      expect(line.adjustmentShares, {'61': 120});
    });

    test('works out what the invoice asks before tax', () {
      expect(VendorBillLine.fromJson(billLineJson()).gross, 1000);
    });

    test('knows when the price is not the PO\'s', () {
      expect(VendorBillLine.fromJson(billLineJson()).priceDiffers, isFalse);
      expect(
        VendorBillLine.fromJson(billLineJson(invoicePrice: '105')).priceDiffers,
        isTrue,
      );
    });

    test('a freight line has no PO price to differ from', () {
      final line = VendorBillLine.fromJson({
        ...billLineJson(invoicePrice: '105'),
        'charge_type': 'FREIGHT',
      });
      expect(line.isGoods, isFalse);
      expect(line.priceDiffers, isFalse);
    });

    test('an old answer has no net amount', () {
      final json = billLineJson()..remove('net_amount');
      expect(VendorBillLine.fromJson(json).netAmount, isNull);
    });
  });

  group('VendorBillRecord', () {
    test('reads the bill from the answer wrapped in data', () {
      final bill = _record();
      expect(bill.id, vendorBillId);
      expect(bill.billNo, 'TCL-BILL-261210-0001');
      expect(bill.billTypeLabel, 'Goods (clears GR-IR / supplier AP)');
      expect(bill.invoiceReceivedDate, '2026-12-11');
      expect(bill.paymentStatus, 'UNPAID');
      expect(bill.supplierName, 'Delta Traders');
      expect(bill.poNo, 'PO-2026-0041');
      expect(bill.gross, 2000);
      expect(bill.vat, 300);
      expect(bill.ait, 100);
      expect(bill.addedByAdjustments, 120);
      expect(bill.totalPayable, 2320);
      expect(bill.priceVariance, 20);
      expect(bill.exchangeRate, 1);
      expect(bill.remarks, 'December delivery');
      expect(bill.lines, hasLength(2));
      expect(bill.adjustments.single.name, 'Freight');
      expect(bill.adjustments.single.overridden, isTrue);
    });

    test('reads an answer that is not wrapped', () {
      expect(VendorBillRecord.fromJson(billJson()).id, vendorBillId);
    });

    test('reads the tax breakdown', () {
      final bill = _record();
      expect(bill.taxLines, hasLength(2));
      expect(bill.taxLines.first.code, 'VAT15');
      expect(bill.taxLines.first.isWithholding, isFalse);
      expect(bill.taxLines.last.isWithholding, isTrue);
      expect(bill.totalVat, 300);
      expect(bill.totalWithheld, 100);
    });

    test('reads the settlement of a posted bill', () {
      final bill = _record(status: 'POSTED');
      expect(bill.isPosted, isTrue);
      expect(bill.settled, 500);
      expect(bill.openAmount, 1820);
      expect(bill.journalDocNo, 'JV-0088');
      expect(bill.journalStatus, 'POSTED');
      expect(bill.events.map((e) => e.kind), [
        'BILL',
        'PAYMENT',
        'ADJUSTMENT',
        'REVERSAL',
      ]);
      expect(bill.events[1].amount, -500);
      expect(bill.events[1].balance, 1820);
      // Only an adjustment, or the reversal of one, leads to its page.
      expect(bill.events.map((e) => e.isAdjustment), [
        false,
        false,
        true,
        true,
      ]);
      expect(bill.events[2].documentId, '33');
      expect(bill.pending.single.document, 'PAY-0010');
      expect(bill.pending.single.amount, 300);
    });

    test('has no voucher before it is posted', () {
      expect(_record().journalDocNo, '');
    });

    test('reads a hold and its reason', () {
      final held = VendorBillRecord.fromJson({
        'data': billJson(status: 'POSTED', hold: true),
      });
      expect(held.paymentHold, isTrue);
      expect(held.holdReason, 'Disputed delivery');
      expect(_record().paymentHold, isFalse);
    });

    test('reads why a bill was rejected', () {
      final bill = _record(status: 'REJECTED');
      expect(bill.rejectionReason, 'Totals do not match');
      expect(bill.rejectedAt, isNotNull);
    });

    test('only a draft or a pending bill can be rejected', () {
      expect(_record().isRejectable, isTrue);
      expect(_record(status: 'PENDING_APPROVAL').isRejectable, isTrue);
      expect(_record(status: 'POSTED').isRejectable, isFalse);
      expect(_record(status: 'REJECTED').isRejectable, isFalse);
      expect(_record(status: 'REVERSED').isRejectable, isFalse);
    });

    test('knows when a line is over tolerance', () {
      expect(_record().hasException, isFalse);
      final json = billJson();
      (json['line_items'] as List).add(
        billLineJson(id: '103', no: 3, match: 'EXCEPTION'),
      );
      expect(VendorBillRecord.fromJson(json).hasException, isTrue);
    });

    test('takes an empty answer', () {
      final bill = VendorBillRecord.fromJson(const {});
      expect(bill.id, '');
      expect(bill.exchangeRate, 1);
      expect(bill.lines, isEmpty);
      expect(bill.events, isEmpty);
      expect(bill.signatoryDetails, isEmpty);
      expect(bill.signatoryHistory, isNull);
      expect(bill.isDraft, isFalse);
    });
  });

  group('VendorBillMatchResult', () {
    test('reads the result from the answer wrapped in data', () {
      final match = VendorBillMatchResult.fromJson({
        'data': vendorBillMatchJson,
      });
      expect(match.matchStatus, 'VARIANCE');
      expect(match.tolerancePercentage, 5);
      expect(match.poValue, 2000);
      expect(match.receivedValue, 2000);
      expect(match.invoiceValue, 2050);
      expect(match.priceVariance, 50);
      expect(match.poExpectedPayable, 2300);
      expect(match.differenceFromPo, 20);
      expect(match.matchedLines, 1);
      expect(match.varianceLines, 1);
      expect(match.exceptionLines, 0);
      expect(match.totalLines, 2);
    });

    test('reads where the variance comes from', () {
      final split = VendorBillMatchResult.fromJson(
        vendorBillMatchJson,
      ).breakdown;
      expect(split?.unitPrice, 50);
      expect(split?.adjustments, 20);
      expect(split?.ppvBase, 70);
    });

    test('has no breakdown, and no PO payable, when the server gives none', () {
      final match = VendorBillMatchResult.fromJson({
        'match_status': 'MATCHED',
        'summary': {'po_value': '10'},
      });
      expect(match.breakdown, isNull);
      expect(match.poExpectedPayable, isNull);
      expect(match.tolerancePercentage, isNull);
      expect(match.poValue, 10);
    });
  });

  group('BillableGrnLine', () {
    test('reads what is left to bill', () {
      final line = BillableGrnLine.fromJson(billableLinesJson.first);
      expect(line.grnLineId, 'gl1');
      expect(line.purchaseOrderId, 'po41');
      expect(line.poNo, 'PO-2026-0041');
      expect(line.itemName, 'Steel Rod 12mm');
      expect(line.poUnitPrice, 100);
      expect(line.availableToBill, 10);
      expect(line.expectedDiscount, 50);
      expect(line.vatPercentage, 15);
      expect(line.aitPercentage, 5);
      final adjustment = line.expectedAdjustments.single;
      expect(adjustment.poAdjustmentId, 'adj9');
      expect(adjustment.isDeduction, isFalse);
      expect(adjustment.amount, 100);
    });

    test('a deduction is told from a charge', () {
      final line = BillableGrnLine.fromJson({
        ...billableLinesJson.first,
        'expected_adjustments': [
          {'po_adjustment': 'a', 'name': 'Rebate', 'direction': 'DEDUCT'},
        ],
      });
      expect(line.expectedAdjustments.single.isDeduction, isTrue);
    });

    test('carries a share of an amount for the quantity billed', () {
      final line = BillableGrnLine.fromJson(billableLinesJson.first);
      expect(line.shareOf(100, 10), 100);
      expect(line.shareOf(100, 5), 50);
      expect(line.shareOf(100, 0), 0);
    });

    test('carries nothing when nothing is available', () {
      final line = BillableGrnLine.fromJson({
        ...billableLinesJson.first,
        'available_to_bill': '0',
      });
      expect(line.shareOf(100, 5), 0);
    });

    test('leaves the rates open when the PO line has none', () {
      final line = BillableGrnLine.fromJson(const {'grn_line': 'x'});
      expect(line.vatPercentage, isNull);
      expect(line.aitPercentage, isNull);
    });
  });

  test('BillSupplier reads the lookup row', () {
    final supplier = BillSupplier.fromJson(const {'id': 31, 'label': 'Delta'});
    expect(supplier.id, '31');
    expect(supplier.label, 'Delta');
  });

  group('VendorBillDraft', () {
    const full = VendorBillDraft(
      supplierId: '31',
      purchaseOrderId: 'po41',
      billType: 'GOODS',
      invoiceNo: '  INV-1 ',
      invoiceDate: '2026-12-10',
      invoiceReceivedDate: '2026-12-11',
      exchangeRate: 2,
      otherCharges: 5,
      remarks: 'r',
      lines: [
        BillLineEntry(
          grnLineId: 'gl1',
          billedQuantity: 3,
          invoiceUnitPrice: 10,
          vatPercentage: 15,
          aitPercentage: 5,
          discount: 1,
        ),
      ],
      adjustmentAmounts: {'adj9': 7},
    );

    test('sends everything that was filled in', () {
      expect(full.toBody(), {
        'purchase_order': 'po41',
        'bill_type': 'GOODS',
        'supplier': '31',
        'supplier_invoice_no': 'INV-1',
        'supplier_invoice_date': '2026-12-10',
        'supplier_invoice_received_date': '2026-12-11',
        'exchange_rate': 2.0,
        'other_charges': 5.0,
        'remarks': 'r',
        'line_items': [
          {
            'grn_line': 'gl1',
            'billed_quantity': 3.0,
            'invoice_unit_price': 10.0,
            'vat_percentage': 15.0,
            'ait_percentage': 5.0,
            'discount_amount': 1.0,
          },
        ],
        'adjustments': [
          {'po_adjustment': 'adj9', 'amount': 7.0},
        ],
      });
    });

    test('leaves out the figures the PO supplies', () {
      const bare = BillLineEntry(
        grnLineId: 'gl1',
        billedQuantity: 3,
        invoiceUnitPrice: 10,
      );
      expect(bare.toBody().keys, [
        'grn_line',
        'billed_quantity',
        'invoice_unit_price',
      ]);
    });

    test('sends no rate, no received date and no adjustments when none', () {
      const draft = VendorBillDraft(
        supplierId: '1',
        purchaseOrderId: 'p',
        billType: 'GOODS',
        invoiceNo: 'x',
        invoiceDate: '2026-12-10',
      );
      final body = draft.toBody();
      expect(body['exchange_rate'], isNull);
      expect(body['supplier_invoice_received_date'], isNull);
      expect(body['other_charges'], 0);
      expect(body['line_items'], isEmpty);
      expect(body['adjustments'], isEmpty);
    });
  });

  group('billEditable and billRound', () {
    test('drop the trailing zeros', () {
      expect(billEditable(10), '10');
      expect(billEditable(10.5), '10.5');
      expect(billEditable(0.1234), '0.123');
      expect(billEditable(100, digits: 6), '100');
      expect(billEditable(2.5, digits: 0), '3');
    });

    test('round to three decimals', () {
      expect(billRound(1.00049), 1);
      expect(billRound(1.0005), 1.001);
      expect(billRound(-2.5004), -2.5);
    });
  });

  group('vendorBillEditBody', () {
    test('is empty when nothing changed', () {
      final record = _record();
      expect(_edit(record), isEmpty);
    });

    test('sends the header fields that changed, and only those', () {
      final record = _record();
      expect(_edit(record, invoiceNo: ' SUP-9 '), {
        'supplier_invoice_no': 'SUP-9',
      });
      expect(_edit(record, invoiceDate: '2026-12-12'), {
        'supplier_invoice_date': '2026-12-12',
      });
      expect(_edit(record, remarks: ' New '), {'remarks': 'New'});
      expect(_edit(record, otherCharges: '5'), {'other_charges': 5.0});
    });

    test('sends the received date, or clears it', () {
      final record = _record();
      expect(_edit(record, receivedDate: '2026-12-14'), {
        'supplier_invoice_received_date': '2026-12-14',
      });
      expect(_edit(record, receivedDate: ''), {
        'supplier_invoice_received_date': null,
      });
    });

    test('takes a blank exchange rate as the PO\'s', () {
      final record = _record();
      expect(_edit(record, exchangeRate: '2'), {'exchange_rate': 2.0});
      expect(_edit(record, exchangeRate: ''), {'exchange_rate': null});
    });

    test('sends a line by its id with what changed on it', () {
      final record = _record();
      final lines = _same(record);
      lines['101']!
        ..billedQuantity = '8'
        ..invoiceUnitPrice = '110'
        ..discount = '5'
        ..vatPercentage = '10'
        ..aitPercentage = '2';
      expect(_edit(record, lines: lines)['line_items'], [
        {
          'id': '101',
          'billed_quantity': 8.0,
          'invoice_unit_price': 110.0,
          'discount_amount': 5.0,
          'vat_percentage': 10.0,
          'ait_percentage': 2.0,
        },
      ]);
    });

    test('leaves a blank line field alone', () {
      final record = _record();
      final lines = _same(record);
      lines['101']!
        ..billedQuantity = ''
        ..invoiceUnitPrice = '120';
      expect(_edit(record, lines: lines)['line_items'], [
        {'id': '101', 'invoice_unit_price': 120.0},
      ]);
    });

    test('leaves out a line with nothing changed', () {
      final record = _record();
      final lines = _same(record);
      lines['102']!.billedQuantity = '3';
      final sent = _edit(record, lines: lines)['line_items'] as List;
      expect(sent.map((l) => (l as Map)['id']), ['102']);
    });

    test('sends a PO charge typed over', () {
      final record = _record();
      expect(_edit(record, adjustments: {'61': '150'})['adjustments'], [
        {'id': '61', 'po_adjustment': '9', 'amount': 150.0},
      ]);
    });

    test('leaves a PO charge alone when it is as it was', () {
      final record = _record();
      expect(_edit(record, adjustments: {'61': '120'}), isEmpty);
    });

    test('sends a reset for a charge that had been typed over', () {
      final record = _record();
      expect(_edit(record, adjustments: {'61': ''})['adjustments'], [
        {'id': '61', 'po_adjustment': '9', 'reset': true},
      ]);
    });

    test('says nothing for a blank charge that followed the PO already', () {
      final json = billJson();
      ((json['adjustments'] as List).first as Map)['amount_overridden'] = false;
      final record = VendorBillRecord.fromJson(json);
      expect(
        vendorBillEditBody(
          record: record,
          invoiceNo: record.invoiceNo,
          invoiceDate: record.invoiceDate ?? '',
          receivedDate: record.invoiceReceivedDate ?? '',
          exchangeRate: '1',
          otherCharges: '',
          remarks: record.remarks,
          lines: _same(record),
          adjustments: {'61': ''},
        ),
        isEmpty,
      );
    });
  });
}
