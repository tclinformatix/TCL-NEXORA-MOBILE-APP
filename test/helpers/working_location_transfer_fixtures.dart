import 'dart:async';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/working_location_transfer_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/my_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/working_location_transfer_details_providers.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/employeeRepositories/working_location_transfer_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'app_shell_fakes.dart';
import 'my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

ApiException transferError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

// ── JSON, in the shapes the serializers send ─────────────────────────────────

Map<String, dynamic> transferEmployeeJson({
  String id = 'EMP-001',
  String name = 'Jane Doe',
}) => {
  'employee_id': id,
  'employee_full_name': name,
  'employee_status': 'Active',
  'employee_department_name': 'Kitchen',
  'employee_designation_name': 'Cook',
};

Map<String, dynamic> transferLocationJson(
  int id,
  String name, {
  String? code,
}) => {'id': id, 'name': name, 'location_code': code};

final Map<String, dynamic> headOffice = transferLocationJson(
  1,
  'Head Office',
  code: 'HQ-01',
);
final Map<String, dynamic> annex = transferLocationJson(
  2,
  'Annex',
  code: 'AN-02',
);

Map<String, dynamic> transferListJson({
  int id = 1,
  String status = 'Draft',
  bool applied = false,
  String? initiatedById,
}) => {
  'id': id,
  'employee_details': transferEmployeeJson(),
  'initiated_by_details': transferEmployeeJson(
    id: initiatedById ?? 'EMP-001',
    name: initiatedById == null ? 'Jane Doe' : 'Hana HR',
  ),
  'current_location_details': headOffice,
  'transferred_location_details': annex,
  'transfer_date': '2026-11-15',
  'status': status,
  'status_display': status,
  'transfer_applied': applied,
  'created_at': '2026-10-28T09:30:00Z',
  'can_edit': status == 'Draft',
  'can_delete': status == 'Draft',
};

WorkingLocationTransferListItem transferItem({
  int id = 1,
  String status = 'Draft',
  bool applied = false,
  String? initiatedById,
}) => WorkingLocationTransferListItem.fromJson(
  transferListJson(
    id: id,
    status: status,
    applied: applied,
    initiatedById: initiatedById,
  ),
);

Map<String, dynamic> transferDetailJson({
  int id = 1,
  String status = 'Draft',
  bool? canEdit,
  bool? canCancel,
  bool? canSubmit,
  Map<String, dynamic>? signatories,
}) => {
  ...transferListJson(id: id, status: status),
  'current_location': 1,
  'transferred_location': 2,
  'reason': 'Closer to the project site',
  'updated_at': '2026-10-28T10:00:00Z',
  'signatory_details': signatories,
  'signatory_history': null,
  'can_edit': canEdit ?? status == 'Draft',
  'can_cancel': canCancel ?? status == 'Draft',
  'can_submit': canSubmit ?? status == 'Draft',
};

WorkingLocationTransferDetail transferDetail({
  int id = 1,
  String status = 'Draft',
  bool? canEdit,
  bool? canCancel,
  bool? canSubmit,
}) => WorkingLocationTransferDetail.fromJson(
  transferDetailJson(
    id: id,
    status: status,
    canEdit: canEdit,
    canCancel: canCancel,
    canSubmit: canSubmit,
  ),
);

const List<EmployeeCompanyOption> defaultTransferCompanies = [
  EmployeeCompanyOption(id: 7, name: 'Alpha Foods'),
  EmployeeCompanyOption(id: 8, name: 'Beta Foods'),
];

List<WorkingLocationTransferLocation> defaultTransferLocations = [
  WorkingLocationTransferLocation.fromJson(annex),
  WorkingLocationTransferLocation.fromJson(
    transferLocationJson(3, 'Depot', code: 'DP-03'),
  ),
];

const List<WorkingLocationTransferEmployeeOption> defaultTransferEmployees = [
  WorkingLocationTransferEmployeeOption(
    employeeId: 'EMP-001',
    firstName: 'Jane',
    lastName: 'Doe',
  ),
  WorkingLocationTransferEmployeeOption(
    employeeId: 'EMP-002',
    firstName: 'John',
    lastName: 'Roe',
  ),
];

UtilsPaginatedList<T> _utilsPage<T>(List<T> items) =>
    UtilsPaginatedList<T>(count: items.length, next: null, results: items);

EmployeePage<T> _page<T>(List<T> items, int page, int pageSize) {
  final start = (page - 1) * pageSize;
  final slice = items.skip(start).take(pageSize).toList();
  return EmployeePage(
    results: slice,
    page: EmployeePageInfo(
      count: items.length,
      totalPages: (items.length / pageSize).ceil().clamp(1, 9999),
      currentPage: page,
      pageSize: pageSize,
    ),
  );
}

// ── Fake repositories ────────────────────────────────────────────────────────

/// The calls both transfer repositories answer. What was asked is recorded
/// (filters are recorded, not applied, because the tests are about what the app
/// sends). A throwing field ([mutationError], [listError], …) refuses the matching
/// call.
mixin FakeTransferApi {
  List<WorkingLocationTransferListItem> transfers = [
    transferItem(id: 2, status: 'Pending'),
    transferItem(id: 1),
  ];
  WorkingLocationTransferDetail detail = transferDetail();

  /// Per-id records, and gates that hold an id's reply until completed (a
  /// slow reply for a row picked before the current one).
  final Map<int, WorkingLocationTransferDetail> detailsById = {};
  final Map<int, Completer<void>> detailGates = {};
  List<EmployeeCompanyOption> companies = defaultTransferCompanies;
  Map<String, String> statuses = workingLocationTransferDefaultStatuses;
  List<WorkingLocationTransferLocation> locations = defaultTransferLocations;

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> locationQueries = [];
  final List<WorkingLocationTransferFormData> created = [];
  final List<(int, WorkingLocationTransferFormData)> updated = [];
  final List<int> cancelled = [];
  final List<int> submitted = [];
  final List<int> detailRequests = [];

  ApiException? utilsError;
  ApiException? listError;
  ApiException? detailError;
  ApiException? mutationError;

  Future<WorkingLocationTransferUtilsResponse> fetchStaticUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return WorkingLocationTransferUtilsResponse(
      companies: companies,
      statuses: statuses,
    );
  }

  Future<UtilsPaginatedList<WorkingLocationTransferLocation>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    locationQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(locations);
  }

  Future<EmployeePage<WorkingLocationTransferListItem>> fetchTransfers({
    int? companyId,
    String? employeeId,
    int? currentLocationId,
    int? transferredLocationId,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'current_location': currentLocationId,
      'transferred_location': transferredLocationId,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return _page(transfers, page ?? 1, pageSize);
  }

  Future<WorkingLocationTransferDetail> fetchDetail(int id) async {
    detailRequests.add(id);
    await detailGates[id]?.future;
    final error = detailError;
    if (error != null) throw error;
    return detailsById[id] ?? detail;
  }

  Future<WorkingLocationTransferDetail> createTransfer(
    WorkingLocationTransferFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return transferDetail(id: 99);
  }

  Future<WorkingLocationTransferDetail> updateTransfer(
    int id,
    WorkingLocationTransferFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id, data));
    return detail;
  }

  Future<void> cancelTransfer(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    cancelled.add(id);
  }

  Future<WorkingLocationTransferDetail> submitTransfer(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(id);
    return detail;
  }
}

class FakeMyTransferRepository extends Fake
    with FakeTransferApi
    implements MyWorkingLocationTransferRepository {}

class FakeEmployeeTransferRepository extends Fake
    with FakeTransferApi
    implements EmployeeWorkingLocationTransferRepository {
  List<WorkingLocationTransferEmployeeOption> employees =
      defaultTransferEmployees;
  final List<Map<String, dynamic>> employeeQueries = [];
  final List<String> historyRequests = [];

  @override
  Future<UtilsPaginatedList<WorkingLocationTransferEmployeeOption>>
  fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(employees);
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) async {
    historyRequests.add(id);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'EmployeeWorkingLocationTransferRequest',
        'record_id': id,
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: EmployeeHistoryByIdData.fromJson,
    );
  }
}

// ── App harness ──────────────────────────────────────────────────────────────

/// Denies by action (like [FakePermissionsProvider]) and, to tell the two
/// features apart, by `feature|action`.
class TransferPermissions extends FakePermissionsProvider {
  final Set<String> deniedPairs;

  TransferPermissions({super.denied, this.deniedPairs = const {}});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed:
            !denied.contains(request.action) &&
            !deniedPairs.contains('${request.feature}|${request.action}'),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

/// One fake per repository, and the routes the app was asked to open.
class TransferFakes {
  final FakeMyTransferRepository my;
  final FakeEmployeeTransferRepository employee;
  final List<RouteSettings> pushed = [];

  TransferFakes({
    FakeMyTransferRepository? my,
    FakeEmployeeTransferRepository? employee,
  }) : my = my ?? FakeMyTransferRepository(),
       employee = employee ?? FakeEmployeeTransferRepository();
}

Widget transferApp(
  TransferFakes fakes, {
  required Widget home,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      fakeCommonPropertiesProvider(),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: TransferPermissions(denied: denied, deniedPairs: deniedPairs),
      ),
      Provider<MyWorkingLocationTransferRepository>.value(value: fakes.my),
      Provider<EmployeeWorkingLocationTransferRepository>.value(
        value: fakes.employee,
      ),
      ChangeNotifierProvider(
        create: (_) => MyWorkingLocationTransfersProvider(repository: fakes.my),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            MyWorkingLocationTransferDetailsProvider(repository: fakes.my),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeWorkingLocationTransfersProvider(
          repository: fakes.employee,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeWorkingLocationTransferDetailsProvider(
          repository: fakes.employee,
        ),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        builder: (context, child) => AppShortcuts(child: child!),
        home: home,
        onGenerateRoute: (settings) {
          fakes.pushed.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('opened')),
          );
        },
      ),
    ),
  );
}

/// A phone-width, very tall view, so a whole list or form is on screen at once (a
/// form is a lazy list: what is off screen is not built, and cannot be tapped).
void sizeForTransfers(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps [home] and lets it load. [denied] / [deniedPairs] withhold permissions.
Future<TransferFakes> openTransfers(
  WidgetTester tester,
  Widget home, {
  TransferFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForTransfers(tester);
  final f = fakes ?? TransferFakes();
  await tester.pumpWidget(
    transferApp(f, home: home, denied: denied, deniedPairs: deniedPairs),
  );
  await tester.pumpAndSettle();
  return f;
}

/// A details page is pushed over a blank one so its back button has somewhere to
/// go.
Future<TransferFakes> openTransferDetails(
  WidgetTester tester,
  Widget details, {
  TransferFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForTransfers(tester);
  final f = fakes ?? TransferFakes();
  await tester.pumpWidget(
    transferApp(
      f,
      denied: denied,
      deniedPairs: deniedPairs,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => details)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return f;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> settleTransferToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder transferField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

/// Opens the dropdown showing [hint] and picks [option].
Future<void> pickTransfer(
  WidgetTester tester,
  String hint,
  String option,
) async {
  // The sheet is on top of the page, whose own text may repeat the hint.
  await tester.tap(find.text(hint).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Finder transferDialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

/// Opens the actions menu: the FAB is the widget's corner button, not its centre
/// (the widget spans the whole expanded menu).
Future<void> expandTransferFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}
