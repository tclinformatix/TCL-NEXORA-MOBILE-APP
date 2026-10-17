import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/applicationTemplates/template_block_models.dart';

import '../helpers/fake_application_template_repository.dart';

void main() {
  group('ModuleSettingsModel', () {
    test('a saved row is configured and keeps every boolean', () {
      final settings = ModuleSettingsModel.fromJson({
        'id': 4,
        'company': 7,
        'company_name': 'Acme',
        'enforce_default_template': false,
        'enable_interest': true,
        'updated_at': '2026-10-01T10:00:00Z',
      });

      expect(settings.id, 4);
      expect(settings.companyId, 7);
      expect(settings.configured, isTrue);
      expect(settings.flag('enforce_default_template'), isFalse);
      expect(settings.flag('enable_interest'), isTrue);
      // Names that are not switches are not mistaken for one.
      expect(settings.flags.containsKey('company_name'), isFalse);
      expect(settings.updatedAt, isNotNull);
    });

    test('the defaults payload for an unconfigured company has no id', () {
      final settings = ModuleSettingsModel.fromJson({
        'id': null,
        'company': 7,
        'configured': false,
        'enforce_default_template': true,
      });

      expect(settings.id, isNull);
      expect(settings.configured, isFalse);
      expect(settings.flags, {'enforce_default_template': true});
      expect(settings.flag('enable_interest'), isFalse);
    });
  });

  group('ApplicationTemplateModel', () {
    test('parses the decimal font size the API sends as text', () {
      final template = ApplicationTemplateModel.fromJson(templateJson());
      expect(template.bodyFontSize, 10.0);
      expect(template.blockCount, 2);
      expect(template.blocks.first['type'], 'letterhead');
    });

    test('survives a sparse payload', () {
      final template = ApplicationTemplateModel.fromJson({'id': '5'});
      expect(template.id, 5);
      expect(template.name, '');
      expect(template.accentColor, kDefaultAccentColor);
      expect(template.bodyFontSize, kDefaultBodyFontSize);
      expect(template.isActive, isTrue);
      expect(template.blocks, isEmpty);
    });
  });

  group('TemplateCatalogue', () {
    test('parses the editor catalogue', () {
      final catalogue = testCatalogue();
      expect(catalogue.blockTypes, contains('body'));
      expect(catalogue.singletonBlocks, contains('letterhead'));
      expect(catalogue.requestFields.first.label, 'Purpose');
      expect(catalogue.salaryFields.single.key, 'monthly_gross');
      expect(catalogue.defaultBlocks, hasLength(4));
      final unavailable = catalogue.placeholders.where((p) => !p.available);
      expect(unavailable.single.key, 'interest_rate');
    });

    test('an empty response is an empty catalogue', () {
      final catalogue = TemplateCatalogue.fromJson({});
      expect(catalogue.blockTypes, isEmpty);
      expect(catalogue.defaultBlocks, isEmpty);
    });
  });

  group('module configuration', () {
    test(
      'each module owns its history block and the early payout its slip',
      () {
        const advance = ApplicationTemplateModuleConfig.advance;
        const loan = ApplicationTemplateModuleConfig.loan;
        const payout = ApplicationTemplateModuleConfig.earlyPayout;

        expect(advance.isBlockAddable('advance_history'), isTrue);
        expect(advance.isBlockAddable('loan_history'), isFalse);
        expect(loan.isBlockAddable('loan_history'), isTrue);
        expect(loan.isBlockAddable('advance_history'), isFalse);
        expect(payout.isBlockAddable('loan_history'), isFalse);
        expect(payout.isBlockAddable('advance_history'), isFalse);

        expect(payout.isBlockAddable('payroll_breakdown'), isTrue);
        expect(advance.isBlockAddable('payroll_breakdown'), isFalse);
        expect(loan.isBlockAddable('body'), isTrue);
      },
    );

    test('they bind the backend\'s module strings and settings routes', () {
      expect(ApplicationTemplateModuleConfig.loan.module, 'LOAN');
      expect(ApplicationTemplateModuleConfig.advance.module, 'SALARY_ADVANCE');
      expect(
        ApplicationTemplateModuleConfig.earlyPayout.module,
        'PAYROLL_PAYMENT_COLLECTION',
      );
      expect(
        ApplicationTemplateModuleConfig.loan.settingsBaseUrl,
        '/service_payroll/loan/settings',
      );
      expect(
        ApplicationTemplateModuleConfig.advance.settingsBaseUrl,
        '/service_payroll/salary-advances/settings',
      );
      expect(
        ApplicationTemplateModuleConfig.earlyPayout.settingsBaseUrl,
        '/service_payroll/payroll-payment-collection/settings',
      );
    });
  });

  group('DraftBlock', () {
    test('a blank block starts at the schema defaults', () {
      final letterhead = DraftBlock.blank('a', 'letterhead');
      expect(letterhead.toJson(), {
        'type': 'letterhead',
        'show_logo': true,
        'show_address': true,
        'align': 'center',
      });
      expect(DraftBlock.blank('b', 'spacer').integer('height', 0), 12);
    });

    test('defaults are copies, not shared state', () {
      final one = DraftBlock.blank('a', 'request_details');
      final two = DraftBlock.blank('b', 'request_details');
      (one.fields['fields'] as List).add('x');
      expect(two.list('fields'), isEmpty);
    });

    test('a stored block keeps its values over the defaults', () {
      final block = DraftBlock.fromJson('a', {
        'type': 'loan_history',
        'limit': 5,
        'include_closed': false,
      });
      expect(block.integer('limit', 10), 5);
      expect(block.flag('include_closed'), isFalse);
      expect(block.flag('show_status'), isTrue);
    });

    test('an unknown block type passes through untouched', () {
      final block = DraftBlock.fromJson('a', {'type': 'future', 'x': 1});
      expect(block.toJson(), {'type': 'future', 'x': 1});
    });

    test('withField does not change the original', () {
      final original = DraftBlock.blank('a', 'body');
      final edited = original.withField('text', 'hello');
      expect(original.text('text'), '');
      expect(edited.text('text'), 'hello');
      expect(edited.id, 'a');
    });
  });

  group('colours', () {
    test('parseHexColor reads #rrggbb with or without the hash', () {
      expect(parseHexColor('#4f46e5'), const Color(0xFF4F46E5));
      expect(parseHexColor('4F46E5'), const Color(0xFF4F46E5));
      expect(parseHexColor('#fff'), isNull);
      expect(parseHexColor('nope'), isNull);
      expect(parseHexColor(null), isNull);
    });

    test('colorToHex is the lower-case form the backend validates', () {
      expect(colorToHex(const Color(0xFFBE123C)), '#be123c');
      expect(colorToHex(const Color(0xFF000000)), '#000000');
    });
  });
}
