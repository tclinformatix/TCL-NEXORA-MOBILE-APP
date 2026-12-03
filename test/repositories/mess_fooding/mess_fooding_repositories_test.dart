import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/messFooding/mess_fooding_header_models.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_disbursement_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

void main() {
  group('MessFoodingCollectionRepository', () {
    testRepository<MessFoodingCollectionRepository>(
      (api) => MessFoodingCollectionRepository(apiService: api),
      [
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, payPeriodId: 5, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.messFoodingCollectionUtils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'pay_period_id': '5',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchCollections',
          (r) => r.fetchCollections(
            companyId: 3,
            headerId: 7,
            startDate: '2026-12-01',
          ),
          method: 'GET',
          path: ApiEndpoints.messFoodingCollectionFetch,
          query: {
            'company_id': '3',
            'mess_fooding_header_id': '7',
            'start_date': '2026-12-01',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'createCollection',
          (r) => r.createCollection({'amount': '50'}),
          method: 'POST',
          path: ApiEndpoints.messFoodingCollectionCreate,
          body: {'amount': '50'},
        ),
        ApiCase(
          'updateCollection',
          (r) => r.updateCollection(2, {'amount': '60'}),
          method: 'PATCH',
          path: ApiEndpoints.messFoodingCollectionUpdate('2'),
          body: {'amount': '60'},
        ),
        ApiCase(
          'deleteCollection',
          (r) => r.deleteCollection(2),
          method: 'DELETE',
          path: ApiEndpoints.messFoodingCollectionDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.messFoodingCollectionHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MessFoodingConfigRepository', () {
    testRepository<MessFoodingConfigRepository>(
      (api) => MessFoodingConfigRepository(apiService: api),
      [
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(),
          method: 'GET',
          path: ApiEndpoints.messFoodingConfigUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLocations',
          (r) => r.fetchLocations(companyId: 3, search: 'HQ'),
          method: 'GET',
          path: ApiEndpoints.messFoodingConfigUtils,
          query: {
            'company_id': '3',
            'location': 'true',
            'location_search': 'HQ',
          },
        ),
        ApiCase(
          'fetchConfigs',
          (r) => r.fetchConfigs(companyId: 3, locationId: 4),
          method: 'GET',
          path: ApiEndpoints.messFoodingConfigFetch,
          query: {'company_id': '3', 'location_id': '4'},
          ok: emptyPage,
        ),
        ApiCase(
          'createConfig',
          (r) => r.createConfig({'location': 4}),
          method: 'POST',
          path: ApiEndpoints.messFoodingConfigCreate,
          body: {'location': 4},
        ),
        ApiCase(
          'deleteConfig',
          (r) => r.deleteConfig(2),
          method: 'DELETE',
          path: ApiEndpoints.messFoodingConfigDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.messFoodingConfigHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MessFoodingDisbursementRepository', () {
    testRepository<MessFoodingDisbursementRepository>(
      (api) => MessFoodingDisbursementRepository(apiService: api),
      [
        ApiCase(
          'fetchDisbursements',
          (r) =>
              r.fetchDisbursements(companyId: 3, headerId: 7, search: 'rice'),
          method: 'GET',
          path: ApiEndpoints.messFoodingDisbursementFetch,
          query: {
            'company_id': '3',
            'mess_fooding_header_id': '7',
            'search': 'rice',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'createDisbursement',
          (r) => r.createDisbursement({'amount': '900'}),
          method: 'POST',
          path: ApiEndpoints.messFoodingDisbursementCreate,
          body: {'amount': '900'},
        ),
        ApiCase(
          'updateDisbursement',
          (r) => r.updateDisbursement(2, {'amount': '950'}),
          method: 'PATCH',
          path: ApiEndpoints.messFoodingDisbursementUpdate('2'),
        ),
        ApiCase(
          'deleteDisbursement',
          (r) => r.deleteDisbursement(2),
          method: 'DELETE',
          path: ApiEndpoints.messFoodingDisbursementDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.messFoodingDisbursementHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MessFoodingHeaderRepository', () {
    testRepository<MessFoodingHeaderRepository>(
      (api) => MessFoodingHeaderRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.messFoodingHeaderUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(
            companyId: 3,
            payPeriods: true,
            payPeriodSearch: 'dec',
          ),
          method: 'GET',
          path: ApiEndpoints.messFoodingHeaderUtils,
          query: {
            'company_id': '3',
            'pay_period': 'true',
            'pay_period_search': 'dec',
          },
        ),
        ApiCase(
          'fetchHeaders',
          (r) => r.fetchHeaders(companyId: 3, payPeriodId: 5, status: 'DRAFT'),
          method: 'GET',
          path: ApiEndpoints.messFoodingHeaderFetch,
          query: {'company_id': '3', 'pay_period_id': '5', 'status': 'DRAFT'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(7),
          method: 'GET',
          path: ApiEndpoints.messFoodingHeaderDetails('7'),
        ),
        ApiCase(
          'createHeader',
          (r) => r.createHeader({'pay_period': 5}),
          method: 'POST',
          path: ApiEndpoints.messFoodingHeaderCreate,
          body: {'pay_period': 5},
        ),
        ApiCase(
          'updateHeader',
          (r) => r.updateHeader(7, {'remarks': 'x'}),
          method: 'PATCH',
          path: ApiEndpoints.messFoodingHeaderUpdate('7'),
        ),
        ApiCase(
          'deleteHeader',
          (r) => r.deleteHeader(7),
          method: 'DELETE',
          path: ApiEndpoints.messFoodingHeaderDelete('7'),
        ),
        ApiCase(
          'submitHeader',
          (r) => r.submitHeader(7),
          method: 'POST',
          path: ApiEndpoints.messFoodingHeaderSubmit('7'),
        ),
        ApiCase(
          'finalizeHeader',
          (r) => r.finalizeHeader(7),
          method: 'POST',
          path: ApiEndpoints.messFoodingHeaderFinalize('7'),
        ),
        ApiCase(
          'bulkAction submit',
          (r) => r.bulkAction(
            action: MessFoodingBulkAction.submit,
            companyId: 3,
            ids: [7, 8],
          ),
          method: 'POST',
          path: ApiEndpoints.messFoodingHeaderBulkSubmit,
          body: {
            'company_id': 3,
            'ids': [7, 8],
          },
        ),
        ApiCase(
          'bulkAction finalize',
          (r) => r.bulkAction(
            action: MessFoodingBulkAction.finalize,
            companyId: 3,
            ids: [7],
          ),
          method: 'POST',
          path: ApiEndpoints.messFoodingHeaderBulkFinalize,
          body: {
            'company_id': 3,
            'ids': [7],
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(7),
          method: 'GET',
          path: ApiEndpoints.messFoodingHeaderHistoryById('7'),
          ok: historyOk,
        ),
      ],
    );
  });
}
