import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/purchase_order_analytics_models.dart';
import 'package:nexora/models/procurementManagement/purchase_order_models.dart';

import '../helpers/purchase_order_fixtures.dart';

void main() {
  group('PoBudgetComparison', () {
    test('reads the summary and the lines', () {
      final budget = PoBudgetComparison.fromJson(orderBudgetJson());

      expect(budget.hasAnyBudget, isTrue);
      expect(budget.currencyCode, 'BDT');
      expect(budget.summary.plannedValue, 24000);
      expect(budget.summary.actualValue, 26050);
      expect(budget.summary.variance, 2050);
      expect(budget.summary.variancePct, closeTo(8.54, 0.001));
      expect(budget.summary.isOver, isTrue);
      expect(budget.summary.overBudgetLineCount, 1);
      expect(budget.summary.unbudgetedLineCount, 1);
      expect(budget.lines, hasLength(2));
      expect(budget.budgeted.map((l) => l.itemName), ['Cement']);
      expect(budget.lines.last.variancePct, isNull);
      expect(budget.hasUomMismatch, isFalse);
    });

    test('notices a line planned in another unit', () {
      final budget = PoBudgetComparison.fromJson({
        'has_any_budget': true,
        'lines': [
          {'line_id': 'a', 'has_budget': true, 'uom_mismatch': true},
        ],
      });

      expect(budget.hasUomMismatch, isTrue);
    });

    test('is under budget when the order costs less', () {
      final budget = PoBudgetComparison.fromJson({
        'summary': {'variance': '-500.000'},
      });

      expect(budget.summary.isOver, isFalse);
      expect(budget.hasAnyBudget, isFalse);
    });

    test('reads nothing as nothing', () {
      final budget = PoBudgetComparison.fromJson(const {});

      expect(budget.lines, isEmpty);
      expect(budget.summary.plannedValue, 0);
      expect(budget.currencyCode, '');
    });
  });

  group('PoPriceHistory', () {
    test('reads the summary, the suppliers and the purchases', () {
      final history = PoPriceHistory.fromJson(orderPriceHistoryJson());

      expect(history.best, 450);
      expect(history.average, 480);
      expect(history.worst, 520);
      expect(history.purchaseCount, 3);
      expect(history.supplierCount, 2);
      expect(history.bySupplier.map((s) => s.supplierName), [
        'Acme Traders',
        'Zenith Supply',
      ]);
      expect(history.bySupplier.first.lastPriceBase, 450);
      expect(history.points, hasLength(3));
      expect(history.points.first.poNo, 'PO-0001');
      expect(history.points.first.purchasedAt, '2026-10-01');
      expect(history.points.first.quantity, 10);
      expect(history.points.first.uom, 'bag');
      expect(history.points.first.unitPrice, 520);
      expect(history.hasHistory, isTrue);
    });

    test('has no history for an item never bought', () {
      final history = PoPriceHistory.fromJson({
        'summary': {'purchase_count': 0},
        'points': const <Object>[],
      });

      expect(history.hasHistory, isFalse);
      expect(history.best, 0);
    });
  });

  group('PoAccountingSummary', () {
    test('reads the payment progress, the receipts and the bills', () {
      final summary = PoAccountingSummary.fromJson(orderAccountingJson());

      expect(summary.progress!.totalPayable, 26897);
      expect(summary.progress!.billed, 20000);
      expect(summary.progress!.settled, 5000);
      expect(summary.progress!.outstanding, 15000);
      final receipt = summary.receipts.single;
      expect(receipt.grnNo, 'GRN-0001');
      expect(receipt.value, 12000);
      expect(receipt.voucher.exists, isTrue);
      expect(receipt.voucher.label, 'JV-0001');
      final bill = summary.bills.single;
      expect(bill.billNo, 'VB-0001');
      expect(bill.invoiceNo, 'INV-77');
      expect(bill.paymentStatus, 'PARTIAL');
      expect(bill.payable, 20000);
      expect(bill.settled, 5000);
      expect(bill.voucher.docNo, 'JV-0002');
    });

    test('has no progress before anything is billed', () {
      final summary = PoAccountingSummary.fromJson({
        'grns': const <Object>[],
        'vendor_bills': const <Object>[],
      });

      expect(summary.progress, isNull);
      expect(summary.receipts, isEmpty);
      expect(summary.bills, isEmpty);
    });

    test('calls a voucher without a number a draft', () {
      const draft = PoVoucherRef(id: 'je-9');

      expect(draft.exists, isTrue);
      expect(draft.label, 'Draft voucher');
      expect(const PoVoucherRef().exists, isFalse);
    });
  });

  group('stock consumed and moved', () {
    test('reads the issues and their totals', () {
      final consumption = PoConsumption.fromJson(orderConsumptionJson());

      expect(consumption.totalQuantity, 10);
      expect(consumption.totalValue, 5169.4);
      final row = consumption.rows.single;
      expect(row.issueNo, 'MI-0001');
      expect(row.issueDate, '2026-12-20');
      expect(row.warehouse, 'Main Store');
      expect(row.costCenter, 'Site A');
      expect(row.itemName, 'Cement');
      expect(row.grnNo, 'GRN-0001');
      expect(row.quantity, 10);
      expect(row.totalCost, 5169.4);
      expect(row.voucher.docNo, 'JV-0003');
    });

    test('reads the transfers, one that was reversed too', () {
      final movement = PoMovement.fromJson({
        ...orderMovementJson(),
        'rows': [
          ...(orderMovementJson()['rows'] as List),
          {
            'stock_transfer_id': 'st-2',
            'transfer_no': 'ST-0002',
            'is_reversed': true,
          },
        ],
      });

      expect(movement.totalQuantity, 4);
      expect(movement.totalValue, 412);
      expect(movement.rows, hasLength(2));
      final first = movement.rows.first;
      expect(first.transferNo, 'ST-0001');
      expect(first.statusLabel, 'Completed');
      expect(first.source, 'Main Store');
      expect(first.destination, 'Site Store');
      expect(first.isReversed, isFalse);
      expect(movement.rows.last.isReversed, isTrue);
    });

    test('read nothing as nothing', () {
      expect(PoConsumption.fromJson(const {}).rows, isEmpty);
      expect(PoMovement.fromJson(const {}).totalValue, 0);
    });
  });

  group('PoEmployeeSettlement', () {
    test('reads the buyer, the balance, the bills and the payments', () {
      final settlement = PoEmployeeSettlement.fromJson(orderSettlementJson());

      expect(settlement.employeeName, 'Salma Akter');
      expect(settlement.grandTotal, 26897);
      final balance = settlement.balance!;
      expect(balance.amountToSettle, 26897);
      expect(balance.companyOwesEmployee, isTrue);
      expect(balance.employeeHoldsAdvance, isFalse);
      expect(balance.totalCredit, 26897);
      final shop = settlement.shops.single;
      expect(shop.shop, 'Rahman Hardware');
      expect(shop.isLocalShop, isTrue);
      expect(shop.document, '114');
      expect(shop.orderedTotal, 25647);
      expect(shop.vat, 1245);
      expect(shop.fullyReceived, isFalse);
      expect(settlement.receipts.single.grnNo, 'GRN-0001');
      expect(settlement.receipts.single.voucher.docNo, 'JV-0005');
      final payment = settlement.payments.single;
      expect(payment.paymentNo, 'PAY-0001');
      expect(payment.method, 'Cash');
      expect(payment.amount, 10000);
    });

    test('names a shop bill by its invoice when it has no challan', () {
      final shop = PoSettlementShop.fromJson({
        'shop': 'Karim Traders',
        'challan_no': '',
        'invoice_no': 'MEMO-9',
      });

      expect(shop.document, 'MEMO-9');
    });

    test('has no balance without an employee purchase account', () {
      final settlement = PoEmployeeSettlement.fromJson({
        'settlement_employee': {'employee_full_name': 'Salma Akter'},
      });

      expect(settlement.balance, isNull);
      expect(settlement.shops, isEmpty);
    });
  });

  group('shop bills of a purchase order', () {
    test('are read with the shop and the number they carry', () {
      final record = PurchaseOrderRecord.fromJson(employeePaidOrderJson());

      expect(record.isEmployeeSettled, isTrue);
      expect(record.settlementEmployeeId, '103');
      expect(record.shopBillCount, 2);
      final first = record.shopBills.first;
      expect(first.id, 'sb-1');
      expect(first.shopId, 'shop-1');
      expect(first.shopName, 'Rahman Hardware');
      expect(first.isLocalShop, isTrue);
      expect(first.challanNo, '114');
      expect(first.documentNo, 'CH-114');
      expect(first.challanDate, '2026-12-17');
      expect(first.lineCount, 1);
      expect(first.label, 'Rahman Hardware — CH-114');
      expect(record.shopBills.last.label, 'Karim Traders — MEMO-9');
    });

    test('name a bill without a number', () {
      const bill = PoShopBill(id: 'x', shopName: 'Rahman Hardware');

      expect(bill.label, 'Rahman Hardware — No challan');
    });

    test('are named by their invoice when there is no challan', () {
      const bill = PoShopBill(
        id: 'x',
        shopName: 'Karim Traders',
        invoiceNo: 'MEMO-9',
      );

      expect(bill.label, 'Karim Traders — MEMO-9');
    });

    test('tell a line which one it was bought on', () {
      final record = PurchaseOrderRecord.fromJson(employeePaidOrderJson());

      expect(record.lines.first.challanId, 'sb-1');
      expect(record.lines.first.challanDocumentNo, 'CH-114');
      expect(record.lines.last.challanId, 'sb-2');
      expect(record.lines.first.aitPercentage, 0);
    });
  });

  group('the cost of an order in stock', () {
    test('is shared out as the server says, and added up', () {
      final record = PurchaseOrderRecord.fromJson(orderRecordJson());

      final cement = record.costAllocation[orderLineId]!;
      expect(cement.taxable, 24900);
      expect(cement.itemCost, 25847);
      expect(cement.unitItemCost, 516.94);
      expect(cement.differs, isTrue);
      expect(cement.adjustments.single.name, 'Freight');
      expect(cement.adjustments.single.amount, 947);
      expect(cement.adjustments.single.inItemCost, isTrue);
      expect(record.stockCosts[orderLineId], 25847);
      expect(record.stockCostTotal, 26928.5);
    });

    test('does not differ when nothing is shared in', () {
      const plain = PoCostAllocation(taxable: 100, itemCost: 100);

      expect(plain.differs, isFalse);
    });

    test('is nothing when the server could not work it out', () {
      final json = orderRecordJson()..['cost_allocation'] = null;
      final record = PurchaseOrderRecord.fromJson(json);

      expect(record.costAllocation, isEmpty);
      expect(record.stockCostTotal, isNull);
    });
  });

  group('PoIntercompany', () {
    test('is read from the order, with what the other side is called', () {
      final record = PurchaseOrderRecord.fromJson(
        orderRecordJson(
          intercompany: {
            'kind': 'sales_order',
            'number': 'SO-0042',
            'status': 'CONFIRMED',
            'link_status': 'AWAITING_GRN',
            'message': 'Waiting.',
            'seller': 'Tanvir Ltd',
            'buyer': 'Other Ltd',
          },
        ),
      );

      final link = record.intercompany!;
      expect(link.label, 'Inter-company Sales Order');
      expect(link.company, 'Tanvir Ltd');
      expect(link.number, 'SO-0042');
      expect(link.message, 'Waiting.');
      // The link's own state is the one worth showing when it needs saying.
      expect(link.shownStatus, 'AWAITING_GRN');
    });

    test('shows the document\'s status when the link is fine', () {
      final link = PoIntercompany.tryParse({
        'kind': 'purchase_order',
        'status': 'APPROVED',
        'link_status': 'LINKED',
        'buyer': 'Other Ltd',
      })!;

      expect(link.shownStatus, 'APPROVED');
      expect(link.label, 'Buyer Purchase Order');
      expect(link.company, 'Other Ltd');
    });

    test('names every kind of document', () {
      String label(String kind) => PoIntercompany(kind: kind).label;

      expect(label('grn'), 'Buyer Goods Receipt');
      expect(label('vendor_bill'), 'Buyer Vendor Bill');
      expect(label('debit_note'), 'Buyer Debit Note');
      expect(label('sales_return'), 'Seller Sales Return');
      expect(label('credit_note'), 'Seller Credit Note');
      expect(label('something_new'), 'Inter-company Document');
    });

    test('is nothing for an order with no twin', () {
      expect(PoIntercompany.tryParse(null), isNull);
      expect(PoIntercompany.tryParse(const {'kind': ''}), isNull);
      expect(
        PurchaseOrderRecord.fromJson(orderRecordJson()).intercompany,
        isNull,
      );
    });
  });
}
