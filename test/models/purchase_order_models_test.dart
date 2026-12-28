import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/purchase_order_models.dart';

import '../helpers/purchase_order_fixtures.dart';

void main() {
  group('PoLineFigures', () {
    test('works a line out from its price, discount and rates', () {
      final line = PoLineFigures.of(
        quantity: 50,
        unitPrice: 500,
        vatPercentage: 5,
        aitPercentage: 2,
        discount: 100,
      );

      expect(line.gross, 25000);
      expect(line.discount, 100);
      expect(line.taxable, 24900);
      expect(line.vat, 1245);
      expect(line.ait, 498);
      expect(line.total, 25647);
    });

    test('rounds each part half up to three places', () {
      final line = PoLineFigures.of(
        quantity: 3,
        unitPrice: 0.333,
        vatPercentage: 15,
      );

      // 0.999 × 15% = 0.14985.
      expect(line.gross, 0.999);
      expect(line.vat, 0.15);
      expect(line.total, 1.149);
    });

    test('rounds away from zero when a discount outgrows the price', () {
      final line = PoLineFigures.of(
        quantity: 1,
        unitPrice: 100,
        vatPercentage: 10,
        discount: 150.005,
      );

      expect(line.taxable, -50.005);
      // −50.005 × 10% = −5.0005, which rounds to −5.001.
      expect(line.vat, -5.001);
    });

    test('is nothing without a quantity', () {
      final line = PoLineFigures.of(quantity: 0, unitPrice: 10);

      expect(line.total, 0);
      expect(const PoLineFigures().total, 0);
    });
  });

  group('PoTotals', () {
    final lines = [
      PoLineFigures.of(
        quantity: 50,
        unitPrice: 500,
        vatPercentage: 5,
        aitPercentage: 2,
        discount: 100,
      ),
      PoLineFigures.of(
        quantity: 10.5,
        unitPrice: 100,
        vatPercentage: 5,
        aitPercentage: 2,
      ),
    ];

    test('adds the lines up part by part', () {
      final totals = PoTotals.of(lines);

      expect(totals.lines.gross, 26050);
      expect(totals.lines.discount, 100);
      expect(totals.lines.taxable, 25950);
      expect(totals.lines.vat, 1297.5);
      expect(totals.lines.ait, 519);
      expect(totals.linesTotal, 26728.5);
      expect(totals.grandTotal, 26728.5);
    });

    test('adds charges and takes deductions off the grand total', () {
      final totals = PoTotals.of(lines, const [
        PoAdjustment(name: 'Freight', amount: 200),
        PoAdjustment(
          name: 'Rebate',
          direction: PoAdjustment.deduct,
          amount: 28.5,
        ),
      ]);

      expect(totals.added, 200);
      expect(totals.deducted, 28.5);
      expect(totals.linesTotal, 26728.5);
      expect(totals.grandTotal, 26900);
    });

    test('is nothing without lines', () {
      expect(PoTotals.of(const []).grandTotal, 0);
    });
  });

  group('poAdjustmentProblems', () {
    test('has none for nothing', () {
      expect(poAdjustmentProblems(const []), isEmpty);
      expect(
        poAdjustmentProblems(const [], linesTotal: -5, taxableTotal: -5),
        isEmpty,
      );
    });

    test('asks for a name and an amount above zero', () {
      expect(
        poAdjustmentProblems(const [
          PoAdjustment(amount: 5),
          PoAdjustment(name: 'Freight'),
        ]),
        [
          'Adjustment 1: name is required.',
          'Freight: enter an amount above 0.',
        ],
      );
    });

    test('refuses deductions that outgrow the lines', () {
      final problems = poAdjustmentProblems(
        const [
          PoAdjustment(
            name: 'Rebate',
            direction: PoAdjustment.deduct,
            amount: 500,
          ),
        ],
        linesTotal: 400,
        taxableTotal: 1000,
      );

      expect(problems.single, contains('grand total cannot be negative'));
    });

    test('refuses deductions in the item cost that outgrow the goods', () {
      const rebate = PoAdjustment(
        name: 'Rebate',
        direction: PoAdjustment.deduct,
        amount: 500,
      );

      expect(
        poAdjustmentProblems(
          const [rebate],
          linesTotal: 2000,
          taxableTotal: 400,
        ).single,
        contains('stock cost would be negative'),
      );
      // Kept out of the item cost, it is only the grand total that counts.
      expect(
        poAdjustmentProblems(
          const [
            PoAdjustment(
              name: 'Rebate',
              direction: PoAdjustment.deduct,
              amount: 500,
              inItemCost: false,
            ),
          ],
          linesTotal: 2000,
          taxableTotal: 400,
        ),
        isEmpty,
      );
    });
  });

  group('PoAdjustment', () {
    test('reads what the server sends', () {
      final adjustment = PoAdjustment.fromJson({
        'id': 'adj-1',
        'name': 'Rebate',
        'direction': 'DEDUCT',
        'amount': '30.500',
        'in_item_cost': false,
      });

      expect(adjustment.isDeduction, isTrue);
      expect(adjustment.amount, 30.5);
      expect(adjustment.inItemCost, isFalse);
      expect(adjustment.toJson(), {
        'name': 'Rebate',
        'direction': 'DEDUCT',
        'amount': '30.500',
        'in_item_cost': false,
      });
    });

    test('counts a row saved before the flag as in the item cost', () {
      final adjustment = PoAdjustment.fromJson({'name': 'Freight'});

      expect(adjustment.direction, PoAdjustment.add);
      expect(adjustment.inItemCost, isTrue);
    });
  });

  group('PurchaseOrderMode', () {
    test('knows which modes start from a source', () {
      expect(PurchaseOrderMode.isFromSource('from_requisition'), isTrue);
      expect(PurchaseOrderMode.isFromSource('from_raised_po'), isTrue);
      expect(PurchaseOrderMode.isFromSource('direct'), isFalse);
      expect(PurchaseOrderMode.labels.keys, [
        'direct',
        'from_requisition',
        'from_raised_po',
      ]);
    });
  });

  group('terms and conditions', () {
    test('read as text, with lists kept as lines', () {
      expect(
        poTermsPlainText(orderTermsHtml),
        'Pay within 30 days.\n• Goods at site\n• Prices fixed',
      );
    });

    test('number an ordered list, and start the count again', () {
      expect(
        poTermsPlainText(
          '<ol><li>First</li><li>Second</li></ol><ol><li>Again</li></ol>',
        ),
        '1. First\n2. Second\n\n1. Again',
      );
    });

    test('keep line breaks, entities and block ends', () {
      expect(
        poTermsPlainText(
          '<h2>Payment</h2><p>Net&nbsp;30 &amp; no &lt;returns&gt;<br>'
          'See &quot;annex&quot; &#39;A&#39;</p><div>Done</div>',
        ),
        'Payment\nNet 30 & no <returns>\nSee "annex" \'A\'\nDone',
      );
    });

    test('read as nothing when empty', () {
      expect(poTermsPlainText(''), '');
      expect(poTermsPlainText('<p></p>'), '');
    });

    test('are written back as one paragraph to a line, escaped', () {
      expect(
        poTermsHtml('Net 15\n\nNo returns & <no> refunds  '),
        '<p>Net 15</p><p><br></p><p>No returns &amp; &lt;no&gt; refunds</p>',
      );
    });

    test('go back as they came when the text was left alone', () {
      final text = poTermsPlainText(orderTermsHtml);

      expect(poTermsForSaving(text, orderTermsHtml), orderTermsHtml);
      expect(poTermsForSaving('  $text\n', orderTermsHtml), orderTermsHtml);
      expect(
        poTermsForSaving('Pay on delivery', orderTermsHtml),
        '<p>Pay on delivery</p>',
      );
    });
  });

  group('Server answers', () {
    test('give a record sensible defaults when they are empty', () {
      final record = PurchaseOrderRecord.fromJson(const {});

      expect(record.status, '');
      expect(record.isDraft, isFalse);
      expect(record.isEditable, isFalse);
      expect(record.isDirect, isFalse);
      expect(record.settlementMode, PurchaseOrderSettlement.supplier);
      expect(record.exchangeRate, 1);
      expect(record.lines, isEmpty);
      expect(record.stockCostTotal, isNull);
      expect(record.requisition, isNull);
      expect(record.canSubmit, isFalse);
      expect(record.termsModified, isFalse);
      expect(record.hasFulfilment, isFalse);
      expect(record.needsSupplier, isFalse);
    });

    test('tell when the terms differ from the template', () {
      final record = PurchaseOrderRecord.fromJson(
        orderRecordJson(terms: '<p>Net 15</p>'),
      );

      expect(record.termsModified, isTrue);
    });

    test('tell what has been received and billed', () {
      final record = PurchaseOrderRecord.fromJson(
        orderRecordJson(status: 'APPROVED', received: true),
      );

      expect(record.hasFulfilment, isTrue);
      expect(record.lines.first.receivedQuantity, 20);
      expect(record.isEditable, isFalse);
    });

    test('mark an order paid for by an employee', () {
      final record = PurchaseOrderRecord.fromJson({
        ...orderRecordJson(supplier: null),
        'settlement_mode': 'EMPLOYEE',
      });

      expect(record.isEmployeeSettled, isTrue);
      expect(record.needsSupplier, isFalse);
    });

    test('leave an order with no source open to a supplier', () {
      final record = PurchaseOrderRecord.fromJson(
        orderRecordJson(
          status: 'PENDING_APPROVAL',
          supplier: null,
          withRfq: false,
        ),
      );

      // A statement's orders carry an RFQ; this one does not.
      expect(record.needsSupplier, isFalse);
      expect(record.canRaiseRfq, isTrue);
    });

    test('suggest the quantity left of a requisition line', () {
      PoSourceLine line(Map<String, dynamic> extra) =>
          PoSourceLine.fromJson({...orderSourceLineJson(), ...extra});

      expect(line({}).suggestedQuantity, 15);
      expect(line({'remaining_po_quantity': '4'}).suggestedQuantity, 4);
      // Everything is ordered already: the whole quantity is offered again.
      expect(line({'ordered_quantity': '20'}).suggestedQuantity, 20);
      expect(line({'ordered_quantity': '30'}).suggestedQuantity, 20);
    });

    test('name a source by its raise and requisition', () {
      expect(
        PoSource.fromJson(const {
          'id': 7,
          'raised_no': 'RFP-1',
          'requisition_no': 'REQ-4',
        }).label,
        'RFP-1 · REQ-4',
      );
      expect(
        PoSource.fromJson(const {'id': 7, 'raised_no': 'RFP-1'}).label,
        'RFP-1',
      );
      expect(
        PoSource.fromJson(const {'id': 7, 'requisition_no': 'REQ-4'}).label,
        'REQ-4',
      );
      expect(PoSource.fromJson(const {'id': 7}).label, '7');
    });

    test('name a currency by its name and code', () {
      PoCurrency currency(Map<String, dynamic> json) =>
          PoCurrency.fromJson({'id': 1, ...json});

      expect(currency({'code': 'BDT', 'name': 'Taka'}).label, 'Taka (BDT)');
      expect(currency({'code': 'BDT'}).label, 'BDT');
      expect(currency({'name': 'Taka'}).label, 'Taka');
      expect(currency({'code': 'BDT', 'name': 'Taka'}).code, 'BDT');
    });

    test('read a terms template by its title or name', () {
      final titled = PoTermsTemplate.fromJson(const {
        'id': 5,
        'title': 'Standard',
        'terms_and_conditions': '<p>Net 30</p>',
      });

      expect(titled.label, 'Standard');
      expect(titled.text, '<p>Net 30</p>');
      expect(
        PoTermsTemplate.fromJson(const {'id': 6, 'name': 'Import'}).label,
        'Import',
      );
      expect(PoTermsTemplate.fromJson(const {'id': 7}).label, '7');
    });

    test('read a status log entry by either name of its fields', () {
      final entry = PoStatusLogEntry.fromJson(const {
        'transaction_type': 'CREATED',
        'performed_by': 'system',
        'performed_at': '2026-12-18T09:30:00Z',
      });

      expect(entry.transaction, 'CREATED');
      expect(entry.performedBy, 'system');
      expect(PoStatusLog.fromJson(const {}).entries, isEmpty);
    });
  });
}
