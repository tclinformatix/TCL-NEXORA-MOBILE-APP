class VoucherTypeHistoryByIdResponse {
  final String id;
  final String code;
  final String name;
  final String sequencePrefix;
  final String companyName;

  VoucherTypeHistoryByIdResponse({
    required this.id,
    required this.code,
    required this.name,
    required this.sequencePrefix,
    required this.companyName
  });

  factory VoucherTypeHistoryByIdResponse.fromJson(Map<String, dynamic> json) => VoucherTypeHistoryByIdResponse(
    id: json['id'],
    code: json['journal_code'],
    name: json['journal_name'],
    sequencePrefix: json['journal_sequence_prefix'],
    companyName: json['company_name'],
  );
}

class VoucherHistoryByIdResponse {
  final String uuid;
  final String companyUuid;
  final String voucherName;
  final String voucherNumber;
  final String status;

  VoucherHistoryByIdResponse({required this.uuid, required this.companyUuid, required this.voucherName, required this.voucherNumber, required this.status});

  factory VoucherHistoryByIdResponse.fromJson(Map<String, dynamic> json) => VoucherHistoryByIdResponse(
    uuid: json['journal_entry_id'],
    companyUuid: json['company'],
    voucherName: json['journal_name'],
    voucherNumber: json['doc_no'],
    status: json['status'],
  );
}