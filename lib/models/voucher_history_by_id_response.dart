class VoucherHistoryByIdResponse {
  final String id;
  final String code;
  final String name;
  final String sequencePrefix;
  final String companyName;

  VoucherHistoryByIdResponse({
    required this.id,
    required this.code,
    required this.name,
    required this.sequencePrefix,
    required this.companyName
  });

  factory VoucherHistoryByIdResponse.fromJson(Map<String, dynamic> json) => VoucherHistoryByIdResponse(
    id: json['id'],
    code: json['journal_code'],
    name: json['journal_name'],
    sequencePrefix: json['journal_sequence_prefix'],
    companyName: json['company_name'],
  );
}