import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/inventoryManagement/uom_conversion_models.dart';

import '../helpers/uom_conversion_fixtures.dart';

void main() {
  group('UomConversion', () {
    test('reads a factor rule', () {
      final rule = UomConversion.fromJson(conversionJson());

      expect(rule.id, conversionId);
      expect(rule.companyId, ownCompanyId);
      expect(rule.companyName, 'Tanvir Ltd');
      expect(rule.fromId, kilogramId);
      expect(rule.fromLabel, 'Kilogram (kg)');
      expect(rule.toLabel, 'Gram (g)');
      expect(rule.fromShort, 'kg');
      expect(rule.toShort, 'g');
      expect(rule.isFormula, isFalse);
      expect(rule.typeLabel, 'Linear factor');
      expect(rule.factor, 1000);
      expect(rule.isActive, isTrue);
    });

    test('reads a formula rule, which has no factor', () {
      final rule = UomConversion.fromJson(formulaConversionJson());

      expect(rule.isFormula, isTrue);
      expect(rule.factor, isNull);
      expect(rule.formula, 'x * 1.8 + 32');
      expect(rule.inverseFormula, '(x - 32) / 1.8');
      expect(rule.isActive, isFalse);
    });

    test('a unit without a symbol goes by its name', () {
      const rule = UomConversion(id: '1', fromName: 'Box', toName: 'Piece');

      expect(rule.fromLabel, 'Box');
      expect(rule.fromShort, 'Box');
      expect(rule.toShort, 'Piece');
    });
  });

  test('a factor loses the zeroes the server pads it with', () {
    expect(uomFactorText(1000), '1000');
    expect(uomFactorText(0.5), '0.5');
    expect(uomFactorText(1.25), '1.25');
    expect(uomFactorText(0.001), '0.001');
    expect(uomFactorText(null), '');
  });

  test('a unit to pick from is named with its symbol', () {
    final unit = UomOption.fromJson(uomChoiceRows.first);

    expect(unit.id, kilogramId);
    expect(unit.label, 'Kilogram (kg)');
    expect(UomOption(id: '1', name: 'Each').label, 'Each');
  });

  group('UomConversionDraft', () {
    test('a factor rule sends no formulas', () {
      const draft = UomConversionDraft(
        type: UomConversionType.factor,
        factor: 2.5,
        formula: 'left over',
      );

      expect(draft.toBody(), {
        'conversion_type': 'FACTOR',
        'is_active': true,
        'factor': 2.5,
      });
    });

    test('a formula rule sends both formulas and no factor', () {
      const draft = UomConversionDraft(
        type: UomConversionType.formula,
        factor: 3,
        formula: ' x * 2 ',
        inverseFormula: ' x / 2 ',
        isActive: false,
      );

      expect(draft.toBody(), {
        'conversion_type': 'FORMULA',
        'is_active': false,
        'formula': 'x * 2',
        'inverse_formula': 'x / 2',
      });
    });

    test('a new rule also says whose it is and between which units', () {
      const draft = UomConversionDraft(
        type: UomConversionType.factor,
        factor: 1,
      );

      expect(draft.toCreateBody(companyId: 'C1', fromId: 'A', toId: 'B'), {
        'company': 'C1',
        'from_uom': 'A',
        'to_uom': 'B',
        ...draft.toBody(),
      });
    });
  });

  group('UomConversionChoices', () {
    test('takes the server\'s lists', () {
      final choices = UomConversionChoices.of(
        ErpStatic.fromJson(const {
          'conversion_type': {'FACTOR': 'By a factor'},
          'variable_types': {'x': 'Amount'},
          'operator_types': {'+': 'Add'},
          'allowed_functions': {'abs': 'Size'},
        }),
      );

      expect(choices.types, {
        'FACTOR': 'By a factor',
        'FORMULA': 'Algebraic formula',
      });
      expect(choices.variables, {'x': 'Amount'});
      expect(choices.operators, {'+': 'Add'});
      expect(choices.functions, {'abs': 'Size'});
    });

    test('offers the two types it can draw, whatever is sent', () {
      final choices = UomConversionChoices.of(
        ErpStatic.fromJson(const {
          'conversion_type': {'LOOKUP': 'From a table'},
        }),
      );

      expect(choices.types.keys, ['FACTOR', 'FORMULA']);
    });

    test('falls back to the server\'s own when nothing came', () {
      final choices = UomConversionChoices.of(const ErpStatic());

      expect(choices.types.keys, ['FACTOR', 'FORMULA']);
      expect(choices.variables.keys, [
        'x',
        'qty',
        'item_weight',
        'item_length',
        'item_width',
        'item_height',
      ]);
      expect(choices.operators.keys, ['+', '-', '*', '/', '//', '%', '**']);
      expect(choices.functions.keys, ['min', 'max', 'abs', 'round']);
    });
  });
}
