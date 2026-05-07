class CurrencyModel {
  final int id;
  final String companyUuid;
  final String code;
  final String name;
  final String symbol;
  final int precision;

  CurrencyModel({
    required this.id,
    required this.companyUuid,
    required this.code,
    required this.name,
    required this.symbol,
    required this.precision
  });

  factory CurrencyModel.fromJson(Map<String, dynamic> json) => CurrencyModel(
    id: json["id"],
    companyUuid: json["company"],
    code: json["code"],
    name: json["name"],
    symbol: json["symbol"],
    precision: json["precision"],
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "company": companyUuid,
    "code": code,
    "name": name,
    "symbol": symbol,
    "precision": precision,
  };
}