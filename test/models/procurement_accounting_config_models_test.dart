import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/procurement_accounting_config_models.dart';

import '../helpers/procurement_config_fixtures.dart';

void main() {
  group('AccountingConfigRecord', () {
    test('reads the company and what each field points at', () {
      final record = AccountingConfigRecord.fromJson(configJson());
      expect(record.id, configId);
      expect(record.companyName, 'Tanvir Ltd');
      expect(record.priceTolerance, '5.000');
      expect(record.createdAt, isNotNull);
      expect(record.updatedAt, isNotNull);
    });

    test('an account reads as its code and name', () {
      final record = AccountingConfigRecord.fromJson(configJson());
      final pick = record.picks['grni_ap_account']!;
      expect(pick.id, '12');
      expect(pick.label, '2.01.001 - Accounts Payable');
    });

    test('a journal reads as its name and category', () {
      final record = AccountingConfigRecord.fromJson(configJson());
      expect(
        record.picks['vendor_bill_journal']!.label,
        'Vendor Bill Journal (PURCHASE)',
      );
    });

    test('an account with no code reads as its name, a journal with no '
        'category as its name', () {
      final record = AccountingConfigRecord.fromJson({
        'default_ap_account': 1,
        'default_ap_account_name': 'Clearing',
        'default_grn_journal': 2,
        'default_grn_journal_name': 'GRN',
      });
      expect(record.picks['default_ap_account']!.label, 'Clearing');
      expect(record.picks['default_grn_journal']!.label, 'GRN');
    });

    test('a field that is not set is not in the picks', () {
      final record = AccountingConfigRecord.fromJson(configJson());
      expect(record.picks.containsKey('other_po_charges_account'), isFalse);
      expect(record.picks.containsKey('purchase_returns_account'), isFalse);
      expect(record.picks.length, 11);
    });

    test('every field of the form can be read back', () {
      final record = AccountingConfigRecord.fromJson(configJson());
      for (final field in accountingConfigFields.where((f) => f.required)) {
        expect(record.picks, contains(field.key), reason: field.key);
      }
    });

    test('the sub-ledger flag is true, false, or null when no account', () {
      expect(
        AccountingConfigRecord.fromJson(configJson()).employeeSubledgerReady,
        isTrue,
      );
      expect(
        AccountingConfigRecord.fromJson(
          configJson(subledgerReady: false),
        ).employeeSubledgerReady,
        isFalse,
      );
      expect(
        AccountingConfigRecord.fromJson(
          configJson(withEmployee: false),
        ).employeeSubledgerReady,
        isNull,
      );
    });

    test('the strictness is kept while the policy is there', () {
      expect(
        AccountingConfigRecord.fromJson(
          configJson(),
        ).employeeSubledgerStrictness,
        'REQUIRED',
      );
      expect(
        AccountingConfigRecord.fromJson(
          configJson(subledgerReady: false),
        ).employeeSubledgerStrictness,
        isNull,
      );
    });

    test('an empty answer reads as an empty record', () {
      final record = AccountingConfigRecord.fromJson(const {});
      expect(record.id, '');
      expect(record.picks, isEmpty);
      expect(record.priceTolerance, isNull);
      expect(record.employeeSubledgerReady, isNull);
    });
  });

  group('AccountingConfigDraft', () {
    const picks = {
      'default_ap_account': '11',
      'grni_ap_account': '12',
      'employee_purchase_account': '',
    };

    test('names the company, a number-like one as a number', () {
      const draft = AccountingConfigDraft(picks: picks, tolerance: 1);
      expect(draft.toBody('3')['company'], 3);
      expect(draft.toBody('c3a8e5b0')['company'], 'c3a8e5b0');
    });

    test('sends every field, so a cleared optional one is cleared', () {
      const draft = AccountingConfigDraft(picks: picks, tolerance: 1);
      final body = draft.toBody('3');
      for (final field in accountingConfigFields) {
        expect(body.containsKey(field.key), isTrue, reason: field.key);
      }
      expect(body['default_ap_account'], '11');
      expect(body['other_po_charges_account'], isNull);
      expect(body['employee_purchase_account'], isNull);
    });

    test('sends the tolerance to three decimals', () {
      const draft = AccountingConfigDraft(picks: picks, tolerance: 5);
      expect(draft.toBody('3')['price_tolerance_percentage'], '5.000');
    });

    group('formatTolerance', () {
      test('keeps what already fits in three decimals', () {
        expect(AccountingConfigDraft.formatTolerance(0), '0.000');
        expect(AccountingConfigDraft.formatTolerance(0.057), '0.057');
        expect(AccountingConfigDraft.formatTolerance(1.005), '1.005');
        expect(AccountingConfigDraft.formatTolerance(100), '100.000');
      });

      test('rounds anything finer up, as the web does', () {
        expect(AccountingConfigDraft.formatTolerance(0.0001), '0.001');
        expect(AccountingConfigDraft.formatTolerance(2.3451), '2.346');
        expect(AccountingConfigDraft.formatTolerance(99.9991), '100.000');
      });
    });
  });

  test('the fields are the thirteen the web has, ten of them required', () {
    expect(accountingConfigFields, hasLength(13));
    expect(accountingConfigFields.where((f) => f.required), hasLength(10));
    expect(accountingConfigFields.where((f) => f.isJournal), hasLength(3));
    expect(accountingConfigFields.map((f) => f.key).toSet(), hasLength(13));
    expect(accountingConfigField('input_vat_account').required, isTrue);
  });
}
