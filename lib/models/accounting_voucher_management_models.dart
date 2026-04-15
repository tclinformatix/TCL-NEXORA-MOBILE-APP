import 'package:nexora/models/signatory_details_model.dart';

class VoucherModelBasic {
  final String uuid;
  final String companyUuid;
  final String voucherTypeUuid;
  final String voucherTypeCode;
  final String voucherTypeName;
  final DateTime date;
  final String periodUuid;
  final String periodName;
  final String voucherNumber;
  final String status;
  final String currencyCode;
  final int lineCount;
  final double totalDebit;
  final double totalCredit;
  final bool canBeResubmitted;

  VoucherModelBasic({
    required this.uuid,
    required this.companyUuid,
    required this.voucherTypeUuid,
    required this.voucherTypeCode,
    required this.voucherTypeName,
    required this.date,
    required this.periodUuid,
    required this.periodName,
    required this.voucherNumber,
    required this.status,
    required this.currencyCode,
    required this.lineCount,
    required this.totalDebit,
    required this.totalCredit,
    required this.canBeResubmitted
  });

  factory VoucherModelBasic.fromJson(Map<String, dynamic> json) {
    return VoucherModelBasic(
      uuid: json['id']?.toString() ?? '',
      companyUuid: json['company']?.toString() ?? '',
      voucherTypeUuid: json['journal']?.toString() ?? '',
      voucherTypeCode: json['journal_code']?.toString() ?? '',
      voucherTypeName: json['journal_name']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      periodUuid: json['period']?.toString() ?? '',
      periodName: json['period_name']?.toString() ?? '',
      voucherNumber: json['doc_no']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      currencyCode: json['currency_code']?.toString() ?? '',
      lineCount: json['line_count'] ?? 0,
      totalDebit: json['total_debit']?.toDouble() ?? 0.0,
      totalCredit: json['total_credit']?.toDouble() ?? 0.0,
      canBeResubmitted: json['can_be_resubmitted'] ?? false,
    );
  }
}

class VoucherEntriesResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<VoucherModelBasic> results;

  VoucherEntriesResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results
  });

  factory VoucherEntriesResponse.fromJson(Map<String, dynamic> json) {
    return VoucherEntriesResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      results: (json['results'] as List).map((e) => VoucherModelBasic.fromJson(e)).toList(growable: false),
    );
  }
}

class VoucherDetailModel {
  final String uuid;
  final String companyUuid;
  final String? companyName;
  final String voucherTypeUuid;
  final String voucherTypeCode;
  final String voucherTypeName;
  final DateTime date;
  final String periodUuid;
  final String periodName;
  final String voucherNumber;
  final String status;
  final String reference;
  final String narration;
  final int currencyId;
  final String currencyCode;
  final String? externalModelContentType;
  final String? externalId;
  final String? externalObjectDisplay;
  final String? externalModelName;
  final String? reversalOf;
  final String coaEntityType;
  final String coaEntityId;
  final String coaEntityName;
  final String referenceId;
  final double? totalDebit;
  final double? totalCredit;
  final List<VoucherLineModel> lines;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;

  VoucherDetailModel({
    required this.uuid,
    required this.companyUuid,
    this.companyName,
    required this.voucherTypeUuid,
    required this.voucherTypeCode,
    required this.voucherTypeName,
    required this.date,
    required this.periodUuid,
    required this.periodName,
    required this.voucherNumber,
    required this.status,
    required this.reference,
    required this.narration,
    required this.currencyId,
    required this.currencyCode,
    required this.externalModelContentType,
    required this.externalId,
    required this.externalObjectDisplay,
    required this.externalModelName,
    required this.reversalOf,
    required this.coaEntityType,
    required this.coaEntityId,
    required this.coaEntityName,
    required this.referenceId,
    this.totalDebit,
    this.totalCredit,
    required this.lines,
    required this.signatoryDetails
  });

  factory VoucherDetailModel.fromJson(Map<String, dynamic> json) {
    return VoucherDetailModel(
      uuid: json['id'],
      companyUuid: json['company'],
      companyName: json['company_name'],
      voucherTypeUuid: json['journal'],
      voucherTypeCode: json['journal_code'],
      voucherTypeName: json['journal_name'],
      date: DateTime.parse(json['date']).toLocal(),
      periodUuid: json['period'],
      periodName: json['period_name'],
      voucherNumber: json['doc_no'],
      status: json['status'],
      reference: json['reference'],
      narration: json['narration'],
      currencyId: json['currency'],
      currencyCode: json['currency_code'],
      externalModelContentType: json['external_model_content_type'],
      externalId: json['external_id'],
      externalObjectDisplay: json['external_object_display'],
      externalModelName: json['external_model_name'],
      reversalOf: json['reversal_of'],
      coaEntityType: json['coa_entity_type'],
      coaEntityId: json['coa_entity_id'],
      coaEntityName: json['coa_entity_name'],
      referenceId: json['reference_id'],
      totalDebit: json['total_debit'] as double?,
      totalCredit: json['total_credit'] as double?,
      lines: (json['lines'] as List).map((x) => VoucherLineModel.fromJson(x)).toList(),
      signatoryDetails: (json['signatory_details'] as Map).map((key, value) {
        return MapEntry(
          int.parse(key),
          (value as List).map((x) {
            return SignatoryDetailModel.fromJson(x);
          }).toList()
        );
      })
    );
  }

  @override
  String toString() {
    return '\n{'
      '\n\tid: $uuid,'
      '\n\tcompany: $companyUuid,'
      '\n\tjournal: $voucherTypeUuid,'
      '\n\tjournal_code: $voucherTypeCode,'
      '\n\tjournal_name: $voucherTypeName,'
      '\n\tdate: ${date.toLocal().toIso8601String()},'
      '\n\tperiod: $periodUuid,'
      '\n\tperiod_name: $periodName,'
      '\n\tdoc_no: $voucherNumber,'
      '\n\tstatus: $status,'
      '\n\treference: $reference,'
      '\n\tnarration: $narration,'
      '\n\tcurrency: $currencyId,'
      '\n\tcurrency_code: $currencyCode,'
      '\n\texternal_model_content_type: $externalModelContentType,'
      '\n\texternal_id: $externalId,'
      '\n\texternal_object_display: $externalObjectDisplay,'
      '\n\texternal_model_name: $externalModelName,'
      '\n\treversal_of: $reversalOf,'
      '\n\tcoa_entity_type: $coaEntityType,'
      '\n\tcoa_entity_id: $coaEntityId,'
      '\n\tcoa_entity_name: $coaEntityName,'
      '\n\treference_id: $referenceId,'
      '\n\tlines: $lines,'
      '\n\tsignatoryDetails: $signatoryDetails'
      '}\n';
  }
}

class VoucherLineModel {
  final String uuid;
  final int lineNumber;
  final int accountNumber;
  final String accountCode;
  final String accountName;
  final String costCenter;
  final String costCenterName;
  final String? description;
  final double? debit;
  final double? credit;

  VoucherLineModel({
    required this.uuid,
    required this.lineNumber,
    required this.accountNumber,
    required this.accountCode,
    required this.accountName,
    required this.costCenter,
    required this.costCenterName,
    required this.description,
    required this.debit,
    required this.credit
  });

  factory VoucherLineModel.fromJson(Map<String, dynamic> json) {
    return VoucherLineModel(
      uuid: json['id'],
      lineNumber: json['line_no'],
      accountNumber: json['account'],
      accountCode: json['account_code'],
      accountName: json['account_name'],
      costCenter: json['cost_center'],
      costCenterName: json['cost_center_name'],
      description: json['description'],
      debit: double.tryParse(json['debit']),
      credit: double.tryParse(json['credit']),
    );
  }
}


const sample =
{
  "company": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
  "journal": "74a5b75b-252d-4373-a67f-0b35a16af0fc",
  "currency": 1,
  "date": "2026-03-15",
  "period": "c3e41386-3ee8-46be-bc80-4ab88919ec1f",
  "reference_id": "",
  "reference": "",
  "narration": "What is Lorem Ipsum? Lorem Ipsum is simply dummy text of the printing and typesetting industry. Lorem Ipsum has been the industry's standard dummy text ever since the 1500s, when an unknown printer took a galley of type and scrambled it to make a type specimen book. It has survived not only five centuries, but also the leap into electronic typesetting, remaining essentially unchanged. It was popularised in the 1960s with the release of Letraset sheets containing Lorem Ipsum passages, and more recently with desktop publishing software like Aldus PageMaker including versions of Lorem Ipsum. Why do we use it? It is a long established fact that a reader will be distracted by the readable content of a page when looking at its layout. The point of using Lorem Ipsum is that it has a more-or-less normal distribution of letters, as opposed to using 'Content here, content here', making it look like readable English. Many desktop publishing packages and web page editors now use Lorem Ipsum as their default model text, and a search for 'lorem ipsum' will uncover many web sites still in their infancy. Various versions have evolved over the years, sometimes by accident, sometimes on purpose (injected humour and the like)."
};