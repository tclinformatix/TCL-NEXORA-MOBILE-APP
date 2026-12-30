import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';

/// How a conversion works: one factor, or a formula each way.
abstract final class UomConversionType {
  static const factor = 'FACTOR';
  static const formula = 'FORMULA';
}

/// What the form and its formula toolbox choose from, as the utils send it.
/// Each falls back to the server's own list when the call did not bring it.
class UomConversionChoices {
  final Map<String, String> types;
  final Map<String, String> variables;
  final Map<String, String> operators;
  final Map<String, String> functions;

  const UomConversionChoices({
    this.types = _types,
    this.variables = _variables,
    this.operators = _operators,
    this.functions = _functions,
  });

  factory UomConversionChoices.of(ErpStatic choices) {
    Map<String, String> read(String key, Map<String, String> fallback) {
      final sent = choices.choice(key);
      return sent.isEmpty ? fallback : sent;
    }

    // The form can only draw the two it knows, and always offers both: the
    // server just names them.
    final types = choices.choice('conversion_type');
    return UomConversionChoices(
      types: {
        for (final MapEntry(key: type, value: name) in _types.entries)
          type: types[type] ?? name,
      },
      variables: read('variable_types', _variables),
      operators: read('operator_types', _operators),
      functions: read('allowed_functions', _functions),
    );
  }

  static const _types = {
    UomConversionType.factor: 'Linear factor',
    UomConversionType.formula: 'Algebraic formula',
  };
  static const _variables = {
    'x': 'X',
    'qty': 'Quantity',
    'item_weight': 'Item Weight',
    'item_length': 'Item Length',
    'item_width': 'Item Width',
    'item_height': 'Item Height',
  };
  static const _operators = {
    '+': 'Addition',
    '-': 'Subtraction',
    '*': 'Multiplication',
    '/': 'Division',
    '//': 'Floor Division',
    '%': 'Modulo',
    '**': 'Power',
  };
  static const _functions = {
    'min': 'Minimum',
    'max': 'Maximum',
    'abs': 'Absolute Value',
    'round': 'Round',
  };
}

/// A unit a conversion starts from or ends in (the `uom` utils list).
class UomOption extends ErpOption {
  final String name;
  final String symbol;

  UomOption({required super.id, this.name = '', this.symbol = ''})
    : super(label: uomLabel(name, symbol));

  factory UomOption.fromJson(Map<String, dynamic> json) => UomOption(
    id: erpText(json['id']),
    name: erpText(json['name']),
    symbol: erpText(json['symbol']),
  );
}

/// "Kilogram (kg)".
String uomLabel(String name, String symbol) =>
    symbol.isEmpty ? name : '$name ($symbol)';

/// A factor as typed: `1000.000` is "1000", `0.500` is "0.5".
String uomFactorText(double? factor) {
  if (factor == null) return '';
  return factor.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
}

/// One conversion rule. The list and the details send the same fields.
class UomConversion {
  final String id;
  final String companyId;
  final String companyName;
  final String fromId;
  final String fromName;
  final String fromSymbol;
  final String toId;
  final String toName;
  final String toSymbol;
  final String type;
  final String typeLabel;
  final double? factor;
  final String formula;
  final String inverseFormula;
  final bool isActive;

  const UomConversion({
    required this.id,
    this.companyId = '',
    this.companyName = '',
    this.fromId = '',
    this.fromName = '',
    this.fromSymbol = '',
    this.toId = '',
    this.toName = '',
    this.toSymbol = '',
    this.type = UomConversionType.factor,
    this.typeLabel = '',
    this.factor,
    this.formula = '',
    this.inverseFormula = '',
    this.isActive = true,
  });

  bool get isFormula => type == UomConversionType.formula;

  String get fromLabel => uomLabel(fromName, fromSymbol);
  String get toLabel => uomLabel(toName, toSymbol);

  /// The short name of each side, for "kg → g".
  String get fromShort => fromSymbol.isEmpty ? fromName : fromSymbol;
  String get toShort => toSymbol.isEmpty ? toName : toSymbol;

  factory UomConversion.fromJson(Map<String, dynamic> json) => UomConversion(
    id: erpText(json['id']),
    companyId: erpText(json['company']),
    companyName: erpText(json['company_name']),
    fromId: erpText(json['from_uom']),
    fromName: erpText(json['from_uom_name']),
    fromSymbol: erpText(json['from_uom_symbol']),
    toId: erpText(json['to_uom']),
    toName: erpText(json['to_uom_name']),
    toSymbol: erpText(json['to_uom_symbol']),
    type: erpOptionalText(json['conversion_type']) ?? UomConversionType.factor,
    typeLabel: erpText(json['conversion_type_display']),
    factor: erpDouble(json['factor']),
    formula: erpText(json['formula']),
    inverseFormula: erpText(json['inverse_formula']),
    isActive: json['is_active'] != false,
  );
}

/// What the create and edit forms send about how the units convert. Only the
/// fields of [type] are sent, so the others stay as the server has them.
class UomConversionDraft {
  final String type;
  final double? factor;
  final String formula;
  final String inverseFormula;
  final bool isActive;

  const UomConversionDraft({
    required this.type,
    this.factor,
    this.formula = '',
    this.inverseFormula = '',
    this.isActive = true,
  });

  Map<String, dynamic> toBody() => {
    'conversion_type': type,
    'is_active': isActive,
    if (type == UomConversionType.factor)
      'factor': factor
    else ...{
      'formula': formula.trim(),
      'inverse_formula': inverseFormula.trim(),
    },
  };

  /// The units and the company are set once, when the rule is made.
  Map<String, dynamic> toCreateBody({
    required String companyId,
    required String fromId,
    required String toId,
  }) => {'company': companyId, 'from_uom': fromId, 'to_uom': toId, ...toBody()};
}
