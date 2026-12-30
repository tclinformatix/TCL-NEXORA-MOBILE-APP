import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

export 'asset_setup_fixtures.dart' show otherCompanyId, ownCompanyId;

const conversionId = '7d2b1c40-3e55-4a91-8f02-6b7c8d9e0f12';
const formulaConversionId = 'conv-2';

const kilogramId = 'uom-kg';
const gramId = 'uom-g';
const celsiusId = 'uom-c';
const fahrenheitId = 'uom-f';

/// The units of the own company, as the `uom` utils list sends them.
const uomChoiceRows = [
  {'id': kilogramId, 'name': 'Kilogram', 'symbol': 'kg'},
  {'id': gramId, 'name': 'Gram', 'symbol': 'g'},
  {'id': celsiusId, 'name': 'Celsius', 'symbol': 'C'},
  {'id': fahrenheitId, 'name': 'Fahrenheit', 'symbol': 'F'},
];

/// Kilograms to grams, by a factor. The list and details send the same.
Map<String, dynamic> conversionJson({
  String id = conversionId,
  String factor = '1000.000',
  bool active = true,
}) => {
  'id': id,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'from_uom': kilogramId,
  'from_uom_name': 'Kilogram',
  'from_uom_symbol': 'kg',
  'to_uom': gramId,
  'to_uom_name': 'Gram',
  'to_uom_symbol': 'g',
  'conversion_type': 'FACTOR',
  'conversion_type_display': 'Linear factor',
  'factor': factor,
  'formula': '',
  'inverse_formula': '',
  'is_active': active,
};

/// Celsius to Fahrenheit, by a formula each way.
Map<String, dynamic> formulaConversionJson({
  String formula = 'x * 1.8 + 32',
  String inverse = '(x - 32) / 1.8',
}) => {
  ...conversionJson(id: formulaConversionId, active: false),
  'from_uom': celsiusId,
  'from_uom_name': 'Celsius',
  'from_uom_symbol': 'C',
  'to_uom': fahrenheitId,
  'to_uom_name': 'Fahrenheit',
  'to_uom_symbol': 'F',
  'conversion_type': 'FORMULA',
  'conversion_type_display': 'Algebraic formula',
  'factor': null,
  'formula': formula,
  'inverse_formula': inverse,
};

/// The ERP's unit conversion endpoints, in memory.
class FakeUomConversionApi extends FakeAssetApi {
  List<Map<String, dynamic>> rows = [conversionJson(), formulaConversionJson()];
  Map<String, dynamic> record = conversionJson();

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.uomConversionUtils) {
      if (query['uom'] == 'true') {
        final search = '${query['uom_search'] ?? ''}'.toLowerCase();
        final found = [
          for (final unit in uomChoiceRows)
            if ('${unit['name']} ${unit['symbol']}'.toLowerCase().contains(
              search,
            ))
              unit,
        ];
        return {
          'uom': {'count': found.length, 'next': null, 'results': found},
        };
      }
      return {
        'conversion_type': {
          'FACTOR': 'Linear factor',
          'FORMULA': 'Algebraic formula',
        },
        'companies': [
          {'id': otherCompanyId, 'reference_id': '6', 'company_name': 'Other'},
          {'id': ownCompanyId, 'reference_id': '7', 'company_name': 'Tanvir'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.uomConversionList) {
      final found = [
        for (final row in rows)
          if (query['company_id'] == ownCompanyId &&
              (query['from_uom'] == null ||
                  row['from_uom'] == query['from_uom']) &&
              (query['to_uom'] == null || row['to_uom'] == query['to_uom']))
            row,
      ];
      return {'count': found.length, 'next': null, 'results': found};
    }
    if (endpoint.endsWith('/details/')) return record;
    return <String, dynamic>{'history': <dynamic>[], 'total_changes': 0};
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.uomConversionCreate) {
      return conversionJson(id: 'conv-9');
    }
    return {'message': 'ok'};
  }
}
