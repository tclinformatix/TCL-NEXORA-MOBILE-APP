import '../common/erp_json.dart';

/// A unit of measurement as the list shows it, and as creating one answers.
class UomRow {
  final String id;
  final String companyId;
  final String companyName;
  final String name;
  final String symbol;

  const UomRow({
    required this.id,
    this.companyId = '',
    this.companyName = '',
    this.name = '',
    this.symbol = '',
  });

  factory UomRow.fromJson(Map<String, dynamic> json) => UomRow(
    id: erpText(json['id']),
    companyId: erpText(json['company']),
    companyName: erpText(json['company_name']),
    name: erpText(json['name']),
    symbol: erpText(json['symbol']),
  );
}

/// One unit, with how many conversion rules start from it and end in it.
class UomRecord {
  final String id;
  final String companyId;
  final String companyName;
  final String name;
  final String symbol;
  final int conversionsFrom;
  final int conversionsTo;

  const UomRecord({
    required this.id,
    this.companyId = '',
    this.companyName = '',
    this.name = '',
    this.symbol = '',
    this.conversionsFrom = 0,
    this.conversionsTo = 0,
  });

  factory UomRecord.fromJson(Map<String, dynamic> json) => UomRecord(
    id: erpText(json['id']),
    companyId: erpText(json['company']),
    companyName: erpText(json['company_name']),
    name: erpText(json['name']),
    symbol: erpText(json['symbol']),
    conversionsFrom: erpInt(json['conversions_as_from_count']) ?? 0,
    conversionsTo: erpInt(json['conversions_as_to_count']) ?? 0,
  );
}

/// What the create and edit forms send. Both are trimmed here, as the server
/// trims them; the symbol's case is kept (`kg`, `mL`).
class UomDraft {
  final String name;
  final String symbol;

  const UomDraft({required this.name, required this.symbol});

  Map<String, dynamic> toBody() => {
    'name': name.trim(),
    'symbol': symbol.trim(),
  };

  /// A new unit is the company's.
  Map<String, dynamic> toCreateBody(String companyId) => {
    'company': companyId,
    ...toBody(),
  };
}
