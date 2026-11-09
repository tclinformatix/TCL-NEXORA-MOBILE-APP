import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/applicationTemplates/template_block_models.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart';

import '../helpers/bank_advice_fixtures.dart';

void main() {
  group('BankAdviceSummary', () {
    test('reads a register row', () {
      final row = BankAdviceSummary.fromJson(
        adviceSummaryJson(total: '2083301'),
      );

      expect(row.id, 1);
      expect(row.referenceNo, 'ADV/2026/0001');
      expect(row.adviceDate, DateTime(2026, 11, 5));
      expect(row.totalAmount, 2083301);
      expect(row.employeeCount, 3);
      expect(row.statusLabel, 'Draft');
      expect(row.coverage, 'Head Office');
    });

    test('a letter raised for hand-picked employees says so', () {
      final row = BankAdviceSummary.fromJson(adviceSummaryJson(locations: []));
      expect(row.coverage, 'Selected employees');
    });

    test('several locations are listed', () {
      final row = BankAdviceSummary.fromJson(
        adviceSummaryJson(locations: ['Head Office', 'Plant 2']),
      );
      expect(row.coverage, 'Head Office, Plant 2');
    });

    test('a status without a display name falls back to the label', () {
      final json = adviceSummaryJson()..['status_display'] = '';
      expect(BankAdviceSummary.fromJson(json).statusLabel, 'Draft');
    });
  });

  group('BankAdviceModel', () {
    test('reads the letter and orders its schedule by serial', () {
      final model = BankAdviceModel.fromJson(
        adviceJson(
          status: 'ISSUED',
          lines: [
            adviceLineJson(id: 2, serial: 2, name: 'Second'),
            adviceLineJson(id: 1, serial: 1, name: 'First'),
          ],
        ),
      );

      expect(
        [for (final l in model.lines) l.employeeName],
        ['First', 'Second'],
      );
      expect(model.employeeCount, 2);
      expect(model.isIssued, isTrue);
      expect(model.isDraft, isFalse);
      expect(model.issuedAt, isNotNull);
      expect(model.companyAccountNo, '0011-223344');
      expect(model.templateName, 'Standard');
    });

    test('rows with no account number are the ones the bank cannot credit', () {
      final model = BankAdviceModel.fromJson(adviceJson());
      expect(model.linesMissingAccount.map((l) => l.employeeName), [
        'Alan Turing',
      ]);
      expect(model.lines.last.missingAccount, isTrue);
      expect(model.lines.first.missingAccount, isFalse);
    });

    test('a blank account counts as missing', () {
      final line = BankAdviceLine.fromJson(adviceLineJson(account: '   '));
      expect(line.missingAccount, isTrue);
    });

    test('a letter with no layout prints the built-in one', () {
      final model = BankAdviceModel.fromJson(adviceJson(templateName: null));
      expect(model.templateId, isNull);
      expect(model.layoutLabel, 'Built-in');
    });

    test('status helpers', () {
      BankAdviceModel of(String status) =>
          BankAdviceModel.fromJson(adviceJson(status: status));
      expect(of('DRAFT').isDraft, isTrue);
      expect(of('DISBURSED').isDisbursed, isTrue);
      expect(of('CANCELLED').isCancelled, isTrue);
    });

    test('the issue answer carries what the bank cannot credit', () {
      final result = BankAdviceActionResult.fromJson({
        ...adviceJson(status: 'ISSUED'),
        'warnings': ['1 employee(s) have no bank account number on record.'],
      });
      expect(result.advice.isIssued, isTrue);
      expect(result.warnings, hasLength(1));
    });
  });

  group('BankAdviceTemplateModel', () {
    test('reads a layout', () {
      final template = BankAdviceTemplateModel.fromJson(
        bankTemplateJson(numberFormat: 'INTERNATIONAL', letterhead: true),
      );
      expect(template.name, 'Standard');
      expect(template.numberFormat, BankAdviceNumberFormat.international);
      expect(template.showLetterhead, isTrue);
      expect(template.bodyFontSize, 10);
      expect(template.blockCount, 5);
      expect(template.accentColor, '#1f4e79');
    });

    test('the letterhead is off and the format Lakh/Crore unless said', () {
      final template = BankAdviceTemplateModel.fromJson({
        'id': 4,
        'company': 7,
        'name': 'Bare',
      });
      expect(template.showLetterhead, isFalse);
      expect(template.numberFormat, BankAdviceNumberFormat.southAsian);
      expect(template.accentColor, kBankAdviceAccentColor);
      expect(template.isActive, isTrue);
    });

    test('number formats are labelled by their example', () {
      expect(
        BankAdviceNumberFormat.labelOf(BankAdviceNumberFormat.southAsian),
        contains('20,83,301'),
      );
      expect(
        BankAdviceNumberFormat.labelOf(BankAdviceNumberFormat.international),
        contains('2,083,301'),
      );
    });
  });

  group('the catalogue', () {
    test('carries the schedule columns and the schema defaults', () {
      final catalogue = TemplateCatalogue.fromJson(bankCatalogueJson());

      expect(catalogue.scheduleColumns.map((c) => c.key), [
        'serial',
        'employee_code',
        'employee_name',
        'amount',
      ]);
      expect(catalogue.scheduleColumns.last.label, 'Amount (Tk.)');
      expect(catalogue.blockSchema['spacer'], {'height': 12});
      expect(catalogue.singletonBlocks, contains('schedule_table'));
    });

    test('an application catalogue has neither', () {
      final catalogue = TemplateCatalogue.fromJson({'placeholders': []});
      expect(catalogue.scheduleColumns, isEmpty);
      expect(catalogue.blockSchema, isEmpty);
    });
  });

  group('DraftBlock defaults', () {
    test(
      'a block takes the defaults it is given, not the application ones',
      () {
        // `subject` exists in both documents with different fields.
        final bank = DraftBlock.blank(
          'b1',
          'subject',
          defaults: kBankAdviceBlockDefaults,
        );
        expect(bank.flag('underline'), isTrue);
        expect(bank.text('text'), '');

        final application = DraftBlock.blank('b2', 'subject');
        expect(application.fields.containsKey('underline'), isFalse);
        expect(application.text('text'), 'Application for {{module_name}}');
      },
    );

    test('a stored block missing keys is filled from the given defaults', () {
      final block = DraftBlock.fromJson('b1', {
        'type': 'schedule_table',
        'heading': 'Mine',
      }, defaults: kBankAdviceBlockDefaults);
      expect(block.text('heading'), 'Mine');
      expect(block.list('columns'), contains('account_number'));
      expect(block.flag('show_totals'), isTrue);
    });

    test('the local mirror holds every block type the catalogue does', () {
      final catalogue = TemplateCatalogue.fromJson(bankCatalogueJson());
      for (final type in catalogue.blockSchema.keys) {
        expect(kBankAdviceBlockDefaults, contains(type), reason: type);
      }
    });
  });
}
