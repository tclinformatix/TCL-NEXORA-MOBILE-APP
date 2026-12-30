import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/inventoryManagement/uom_models.dart';

import '../helpers/uom_fixtures.dart';

void main() {
  group('UomRow', () {
    test('reads the list\'s row', () {
      final row = UomRow.fromJson(uomRowJson());

      expect(row.id, uomId);
      expect(row.companyId, ownCompanyId);
      expect(row.companyName, 'Tanvir Ltd');
      expect(row.name, 'Kilogram');
      expect(row.symbol, 'KG');
    });

    test('takes ids sent as numbers, and missing text as empty', () {
      final row = UomRow.fromJson({'id': 12, 'company': 3});

      expect(row.id, '12');
      expect(row.companyId, '3');
      expect(row.name, '');
      expect(row.symbol, '');
      expect(row.companyName, '');
    });
  });

  group('UomRecord', () {
    test('reads the conversion rule counts', () {
      final record = UomRecord.fromJson(uomRecordJson(from: 4, to: 7));

      expect(record.name, 'Kilogram');
      expect(record.conversionsFrom, 4);
      expect(record.conversionsTo, 7);
    });

    test('counts sent as text, or not at all', () {
      expect(
        UomRecord.fromJson({'conversions_as_from_count': '3'}).conversionsFrom,
        3,
      );
      final bare = UomRecord.fromJson({'id': 'x'});
      expect(bare.conversionsFrom, 0);
      expect(bare.conversionsTo, 0);
    });
  });

  group('UomDraft', () {
    const draft = UomDraft(name: '  Millilitre ', symbol: ' mL ');

    test('trims both, keeping the symbol\'s case', () {
      expect(draft.toBody(), {'name': 'Millilitre', 'symbol': 'mL'});
    });

    test('a new unit names its company', () {
      expect(draft.toCreateBody('c-1'), {
        'company': 'c-1',
        'name': 'Millilitre',
        'symbol': 'mL',
      });
    });
  });
}
