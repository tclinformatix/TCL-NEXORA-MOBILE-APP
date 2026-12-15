import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/accounting/accounting_voucher_management_models.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/services/download_manager.dart';

class _Downloads extends Fake implements DownloadManager {}

/// 31 vouchers: one more than a page holds.
class _Vouchers extends Fake implements AccountingVoucherRepository {
  final queries = <Map<String, Object?>>[];

  @override
  Future<VoucherEntriesResponse> fetchVoucherEntries({
    required String companyUuid,
    String? voucherTypeUuid,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? voucherEntryStatus,
    String? search,
    int? page,
    int pageSize = 30,
    CancelToken? cancelToken,
  }) async {
    queries.add({
      'search': search,
      'status': voucherEntryStatus,
      'page': page,
      'page_size': pageSize,
    });
    final first = (page! - 1) * pageSize;
    return VoucherEntriesResponse.fromJson({
      'count': 31,
      'total_pages': (31 / pageSize).ceil(),
      'current_page': page,
      'results': [
        for (var i = first; i < first + pageSize && i < 31; i++)
          {'id': 'v$i', 'voucher_number': 'JV-$i'},
      ],
    });
  }
}

void main() {
  late _Vouchers repository;
  late AccountingVoucherManagementProvider provider;

  setUp(() {
    repository = _Vouchers();
    provider = AccountingVoucherManagementProvider(
      repository: repository,
      downloadManager: _Downloads(),
    );
  });

  test('the next page and a filter both keep the search', () async {
    await provider.selectCompany('c1');
    await provider.handleSearch(' cash ');
    await provider.list.loadMore();
    expect(provider.vouchers, hasLength(31));
    expect(repository.queries.last['search'], 'cash');
    expect(repository.queries.last['page'], 2);

    await provider.selectVoucherStatus('DRAFT');
    expect(provider.vouchers, hasLength(30));
    expect(repository.queries.last, {
      'search': 'cash',
      'status': 'DRAFT',
      'page': 1,
      'page_size': 30,
    });
  });

  test('clearing the filters drops the company and asks for nothing', () async {
    await provider.selectCompany('c1');
    final asked = repository.queries.length;

    await provider.clearFilters();

    expect(repository.queries, hasLength(asked));
    expect(provider.vouchers, isEmpty);
    expect(provider.vouchersStatus, DataUiStatus.initial);
  });
}
