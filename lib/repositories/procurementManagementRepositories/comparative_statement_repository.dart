import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// What the server answers a new statement with.
typedef ComparisonCreated = ({String id, String comparisonNo});

/// Comparative statements: the supplier quotations of an RFQ side by side, and
/// who each item is given to.
class ComparativeStatementRepository extends ErpApiRepository {
  ComparativeStatementRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<ComparisonRow>> fetchComparisons({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.comparisonList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    ComparisonRow.fromJson,
  );

  Future<ComparisonRecord> fetchRecord(String id) async =>
      ComparisonRecord.fromJson(
        await getJson(ApiEndpoints.comparisonDetails(id)),
      );

  /// The server needs a published RFQ and submitted quotations of it.
  Future<ComparisonCreated> create({
    required String rfqId,
    required List<String> quotationIds,
    required String notes,
  }) async {
    final answer = await postJson(ApiEndpoints.comparisonCreate, {
      'rfq_id': rfqId,
      'compared_quotation_ids': quotationIds,
      'recommendation_notes': notes,
    });
    final data = answer['data'];
    final json = data is Map ? Map<String, dynamic>.from(data) : answer;
    return (
      id: '${json['id'] ?? ''}',
      comparisonNo: '${json['comparison_no'] ?? ''}',
    );
  }

  /// Gives one item to the supplier whose price [quotationLineId] is, or takes
  /// its award back when that is null. The server reads the notes of neither
  /// award call, but the web sends them.
  Future<void> awardLine(
    String id, {
    required String rfqLineId,
    required String? quotationLineId,
    String notes = '',
  }) => postJson(ApiEndpoints.comparisonAwardLine(id), {
    // A line's id is a number, which the grid sends as one.
    'rfq_line_item_id': int.tryParse(rfqLineId) ?? rfqLineId,
    'supplier_quotation_line_id': quotationLineId == null
        ? null
        : int.tryParse(quotationLineId) ?? quotationLineId,
    'award_notes': notes,
  });

  /// Gives every item to one quotation's supplier.
  Future<void> awardAll(
    String id, {
    required String quotationId,
    String notes = '',
  }) => postJson(ApiEndpoints.comparisonAwardAll(id), {
    'supplier_quotation_id': quotationId,
    'award_notes': notes,
  });

  /// Sends the statement to its signatories. Approving and rejecting is theirs
  /// to do, from the signatory modal.
  Future<void> submit(String id) =>
      postJson(ApiEndpoints.comparisonSubmit(id), const {});

  /// Returns a rejected statement to a draft.
  Future<void> redraft(String id) =>
      postJson(ApiEndpoints.comparisonRedraft(id), const {});

  Future<void> cancel(String id) =>
      postJson(ApiEndpoints.comparisonCancel(id), const {});

  /// Where the statement's PDF is downloaded from.
  String exportPdfUrl(String id) => absoluteUrl(
    Uri(
      path: ApiEndpoints.comparisonExportPdf,
      queryParameters: {'comparison_id': id},
    ).toString(),
  );
}
