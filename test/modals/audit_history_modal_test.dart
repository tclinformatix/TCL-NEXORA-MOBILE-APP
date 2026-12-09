import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_server.dart';

const _endpoint = '/audit/leave/';

/// Answers each drill-down level the way the backend does: no params → years,
/// year → months, year+month → dates, year+month+date → entries.
FakeResponse _levels(RecordedRequest r) {
  final q = r.uri.queryParameters;
  if (q['search'] == 'boom') {
    return const FakeResponse(500, {'detail': 'History is down.'});
  }
  if (q.containsKey('date')) {
    return const FakeResponse(200, {
      'model_name': 'Leave Application',
      'total_changes': 2,
      'history': [
        {
          'id': '1',
          'action': 'update',
          'action_display': 'Updated',
          'performed_by': 'Rahim',
          'summary': 'Status changed',
          'timestamp': '2026-03-04T10:00:00Z',
          'changes_made': [
            {
              'field': 'status',
              'old_value': 'pending',
              'new_value': 'approved',
            },
          ],
        },
      ],
    });
  }
  if (q.containsKey('month')) {
    return const FakeResponse(200, {
      'dates': ['04'],
    });
  }
  if (q.containsKey('year')) {
    return const FakeResponse(200, {
      'months': [
        {'month': 3, 'month_name': 'March'},
      ],
    });
  }
  return const FakeResponse(200, {
    'model_name': 'Leave Application',
    'years': ['2026', '2025'],
  });
}

void main() {
  late FakeServer server;
  late ApiService api;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = AuthStorage();
    await storage.saveTokens(AuthTokens(access: 'a', refresh: 'r'));
    server = FakeServer();
    api = ApiService(authStorage: storage, dio: server.dio());
  });

  tearDown(() => api.dispose());

  Future<void> pumpModal(
    WidgetTester tester, {
    Map<String, dynamic>? extra,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AuditHistoryModal(
              baseEndpoint: _endpoint,
              fallbackModelName: 'Fallback',
              extraQueryParams: extra,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder dateField(int i) => find
      .descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      )
      .at(i);

  List<Map<String, String>> sentParams() =>
      server.requests.map((r) => r.uri.queryParameters).toList();

  testWidgets('drills down year → month → date → entries', (tester) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester, extra: {'company': 'c-1'});

    expect(find.text('Leave Application'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(sentParams().single, {'company': 'c-1'});

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(find.text('March'), findsWidgets);
    expect(sentParams().last, {'company': 'c-1', 'year': '2026'});

    await tester.tap(find.text('March').last);
    await tester.pumpAndSettle();
    expect(find.text('March 04, 2026'), findsOneWidget);
    expect(sentParams().last, {'company': 'c-1', 'year': '2026', 'month': '3'});

    await tester.tap(find.text('March 04, 2026'));
    await tester.pumpAndSettle();
    expect(sentParams().last['date'], '04');
    expect(find.text('2 Records'), findsOneWidget);
    expect(find.textContaining('Rahim', findRichText: true), findsWidgets);

    // Back walks up one level at a time.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('March 04, 2026'), findsOneWidget);
    expect(find.text('2 Records'), findsNothing);

    // The home crumb jumps straight back to the years.
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('2025'), findsOneWidget);
  });

  testWidgets('a refusal shows the server message, and Retry asks again', (
    tester,
  ) async {
    var fail = true;
    server.on(
      'GET',
      _endpoint,
      (r) => fail
          ? const FakeResponse(403, {'detail': 'You cannot see this history.'})
          : _levels(r),
    );
    await pumpModal(tester);

    expect(find.text('You cannot see this history.'), findsOneWidget);
    expect(find.text('Fallback'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(server.requests, hasLength(2));
  });

  testWidgets('no years reads as no history', (tester) async {
    server.on('GET', _endpoint, (_) => const FakeResponse(200, {'years': []}));
    await pumpModal(tester);
    expect(find.text('No history found'), findsOneWidget);
  });

  testWidgets('an unreachable server says so', (tester) async {
    server.handle((_) => throw StateError('socket closed'));
    await pumpModal(tester);
    expect(find.textContaining('Network error'), findsOneWidget);
  });

  testWidgets('search is debounced, sent at every level and can be cleared', (
    tester,
  ) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester);

    await tester.enterText(find.byType(TextFormField).first, 'rahim');
    await tester.pump(const Duration(milliseconds: 200));
    expect(server.requests, hasLength(1), reason: 'still typing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(sentParams().last, {'search': 'rahim'});
    expect(find.text('Search: rahim'), findsOneWidget);

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(sentParams().last, {'search': 'rahim', 'year': '2026'});

    // Clearing the search starts over from the years.
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(sentParams().last, isEmpty);
    expect(find.text('Search: rahim'), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets('a failing search shows the error on the years page', (
    tester,
  ) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester);
    await tester.enterText(find.byType(TextFormField).first, 'boom');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('History is down.'), findsOneWidget);
  });

  testWidgets('the date filter dialog resets and closes', (tester) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester);

    await tester.tap(find.byTooltip('Filter by date'));
    await tester.pumpAndSettle();
    expect(find.text('Filter by Date'), findsOneWidget);

    await tester.tap(dateField(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(sentParams().last.containsKey('start_date'), isTrue);

    await tester.tap(dateField(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(sentParams().last.keys, containsAll(['start_date', 'end_date']));

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(sentParams().last, isEmpty);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Filter by Date'), findsNothing);
  });

  testWidgets('date chips clear one bound at a time', (tester) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester);

    await tester.tap(find.byTooltip('Filter by date'));
    await tester.pumpAndSettle();
    await tester.tap(dateField(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(dateField(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.textContaining('From: '), findsOneWidget);
    expect(find.textContaining('To: '), findsOneWidget);

    Finder clearOf(String prefix) => find.descendant(
      of: find
          .ancestor(of: find.textContaining(prefix), matching: find.byType(Row))
          .first,
      matching: find.byIcon(Icons.close_rounded),
    );

    await tester.tap(clearOf('From: '));
    await tester.pumpAndSettle();
    expect(find.textContaining('From: '), findsNothing);
    expect(sentParams().last.keys, ['end_date']);

    await tester.tap(clearOf('To: '));
    await tester.pumpAndSettle();
    expect(sentParams().last, isEmpty);
  });

  testWidgets('the year crumb returns to the months; close pops', (
    tester,
  ) async {
    server.on('GET', _endpoint, _levels);
    await pumpModal(tester);
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('March').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(find.text('March'), findsWidgets);
    expect(find.text('March 04, 2026'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('2025'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AuditHistoryModal), findsNothing);
  });
}
