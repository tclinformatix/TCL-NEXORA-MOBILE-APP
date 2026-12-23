import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/procurementManagement/terms_and_conditions_models.dart';

import '../helpers/terms_fixtures.dart';

void main() {
  group('TermsRow', () {
    test('reads what the list sends', () {
      final row = TermsRow.fromJson(termsRowJson());
      expect(row.id, termsId);
      expect(row.title, 'Standard Purchase Terms');
      expect(row.companyName, 'Tanvir Ltd');
      expect(row.isActive, isTrue);
      expect(row.createdAt, '2026-12-01T09:30:00+06:00');
    });

    test('an inactive template is inactive, a missing flag is active', () {
      expect(TermsRow.fromJson(termsRowJson(active: false)).isActive, isFalse);
      expect(TermsRow.fromJson({'id': 1}).isActive, isTrue);
    });

    test('an empty answer is a row with nothing in it', () {
      final row = TermsRow.fromJson(const {});
      expect(row.id, '');
      expect(row.title, '');
      expect(row.createdAt, isNull);
    });
  });

  group('TermsRecord', () {
    test('reads the template with its text and suppliers', () {
      final record = TermsRecord.fromJson(termsRecordJson());
      expect(record.title, 'Standard Purchase Terms');
      expect(record.companyId, isNotEmpty);
      expect(record.companyName, 'Tanvir Ltd');
      expect(record.termsText, startsWith('<p><strong>Payment</strong>'));
      expect(record.suppliers.map((s) => (s.id, s.label)), [
        ('sup-1', 'Acme Traders'),
      ]);
      expect(record.createdByName, 'Rahim Uddin');
      expect(record.updatedByName, 'Salma Akter');
      expect(record.updatedAt, isNotNull);
    });

    test('a template never changed has no update', () {
      final record = TermsRecord.fromJson(termsRecordJson(updated: false));
      expect(record.updatedAt, isNull);
      expect(record.updatedByName, '');
    });

    test('no suppliers is a template for every supplier', () {
      final record = TermsRecord.fromJson(termsRecordJson(suppliers: const []));
      expect(record.suppliers, isEmpty);
    });

    test('suppliers may come with numeric ids', () {
      final record = TermsRecord.fromJson(
        termsRecordJson(
          suppliers: const [
            {'id': 4, 'supplier_name': 'Nur Depot'},
          ],
        ),
      );
      expect(record.suppliers.single.id, '4');
    });

    test('an empty answer reads as an empty, active record', () {
      final record = TermsRecord.fromJson(const {});
      expect(record.id, '');
      expect(record.termsText, '');
      expect(record.suppliers, isEmpty);
      expect(record.isActive, isTrue);
    });
  });

  group('TermsDraft', () {
    const draft = TermsDraft(
      title: '  Terms  ',
      termsText: '<p>Net 30</p>',
      supplierIds: ['12', 'sup-2', '0'],
    );

    test('trims the title and keeps the text as it is', () {
      final body = draft.toBody();
      expect(body['title'], 'Terms');
      expect(body['terms_and_conditions'], '<p>Net 30</p>');
      expect(body['is_active'], isTrue);
    });

    test('sends ids that look like numbers as numbers, as the web does', () {
      expect(draft.toBody()['for_supplier'], [12, 'sup-2', 0]);
    });

    test('a new template names its company', () {
      expect(draft.toCreateBody('3')['company'], 3);
      expect(draft.toCreateBody(ownCompanyKey)['company'], ownCompanyKey);
      expect(draft.toCreateBody('3').keys, containsAll(draft.toBody().keys));
    });

    test('an edit does not send the company', () {
      expect(draft.toBody().containsKey('company'), isFalse);
    });

    test('no suppliers goes as an empty list: a template for everyone', () {
      const everyone = TermsDraft(title: 'T', termsText: '<p>x</p>');
      expect(everyone.toBody()['for_supplier'], isEmpty);
    });
  });
}

const ownCompanyKey = 'c3a8e5b0-21d4-47fa-8e6b-9d0f7a1c3e52';
