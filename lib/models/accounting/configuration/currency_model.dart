import 'package:nexora/utils/json_read.dart';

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
    id: jsonInt(json["id"]),
    companyUuid: jsonString(json["company"]),
    code: jsonString(json["code"]),
    name: jsonString(json["name"]),
    symbol: jsonString(json["symbol"]),
    precision: jsonInt(json["precision"]),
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