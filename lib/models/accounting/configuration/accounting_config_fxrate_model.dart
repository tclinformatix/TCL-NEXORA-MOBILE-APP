import 'package:nexora/utils/json_read.dart';

final sample = {
  "id": "6dd4931d-96f7-4f96-ade3-591f5e0c6ae7",
  "from_currency": 6,
  "to_currency": 1,
  "from_currency_code": "USD",
  "to_currency_code": "BDT",
  "rate": "122.249389",
  "date": "2025-10-26",
  "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893"
};

class FxRateModel {
  final String id;
  final int fromCurrencyId;
  final int toCurrencyId;
  final String fromCurrencyCode;
  final String toCurrencyCode;
  final String rate;
  final DateTime date;
  final String companyUuid;

  FxRateModel({
    required this.id,
    required this.fromCurrencyId,
    required this.toCurrencyId,
    required this.fromCurrencyCode,
    required this.toCurrencyCode,
    required this.rate,
    required this.date,
    required this.companyUuid
  });

  factory FxRateModel.fromJson(Map<String, dynamic> json) {
    return FxRateModel(
      id: jsonString(json['id']),
      fromCurrencyId: jsonInt(json['from_currency']),
      toCurrencyId: jsonInt(json['to_currency']),
      fromCurrencyCode: jsonString(json['from_currency_code']),
      toCurrencyCode: jsonString(json['to_currency_code']),
      rate: jsonString(json['rate']),
      date: jsonDate(json['date']),
      companyUuid: jsonString(json['company']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'from_currency': fromCurrencyId,
    'to_currency': toCurrencyId,
    'from_currency_code': fromCurrencyCode,
    'to_currency_code': toCurrencyCode,
    'rate': rate,
    'date': date.toIso8601String(),
    'company': companyUuid,
  };
}