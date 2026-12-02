import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/notifications/notification_models.dart';
import 'package:nexora/repositories/notification_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/live_socket.dart';
import 'package:nexora/utils/api_exception.dart';

class _Api extends Fake implements ApiService {}

/// A live socket that answers from a script instead of the network.
class _Live extends LiveSocket {
  _Live() : super(fetchTicket: () async => null, socketUri: (_) => Uri());

  final List<Map<String, dynamic>> sent = [];
  Object? answer;

  @override
  Future<Map<String, dynamic>> request(
    Map<String, dynamic> payload, {
    String reply = 'notifications',
  }) async {
    sent.add(payload);
    final result = answer;
    if (result is LiveSocketException) throw result;
    return result! as Map<String, dynamic>;
  }
}

Map<String, dynamic> _reply() => {
  'type': 'notifications',
  'notifications': {
    'count': 1,
    'unread_count': 9,
    'current_page': 2,
    'total_pages': 3,
    'results': [
      {
        'id': 7,
        'read': false,
        'notification': {'id': 'n7', 'title': 'Leave approved'},
      },
    ],
  },
};

void main() {
  test('a date range is asked of the live socket, as the web does', () async {
    final live = _Live()..answer = _reply();
    final repository = NotificationRepository(apiService: _Api(), live: live);

    final page = await repository.fetchPage(
      page: 2,
      unreadOnly: true,
      size: 15,
      range: NotificationRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 9),
      ),
    );

    expect(live.sent.single, {
      'action': 'fetch-notifications',
      'page': 2,
      'page_size': 15,
      'unread_only': true,
      'start_date': '2026-12-01',
      'end_date': '2026-12-09',
    });
    expect(page.items.single.title, 'Leave approved');
    expect(page.page, 2);
    expect(page.hasMore, isTrue);
  });

  test('a range with one end sends only that end', () async {
    final live = _Live()..answer = _reply();
    final repository = NotificationRepository(apiService: _Api(), live: live);

    await repository.fetchPage(range: NotificationRange(end: DateTime(2026, 12, 9)));

    expect(live.sent.single.containsKey('start_date'), isFalse);
    expect(live.sent.single['end_date'], '2026-12-09');
    expect(live.sent.single['unread_only'], isFalse);
  });

  test('a lost connection is reported as an error to show, not a crash', () async {
    final live = _Live()..answer = const LiveSocketException('It closed.');
    final repository = NotificationRepository(apiService: _Api(), live: live);

    await expectLater(
      repository.fetchPage(range: NotificationRange(start: DateTime(2026, 12, 1))),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          allOf(contains('live connection'), contains('It closed.')),
        ),
      ),
    );
  });

  test('a reply that is not a page is refused', () async {
    final live = _Live()..answer = {'type': 'notifications'};
    final repository = NotificationRepository(apiService: _Api(), live: live);

    await expectLater(
      repository.fetchPage(range: NotificationRange(start: DateTime(2026, 12, 1))),
      throwsA(isA<ApiException>()),
    );
  });

  test('without the socket a range cannot be read', () async {
    final repository = NotificationRepository(apiService: _Api());

    await expectLater(
      repository.fetchPage(range: NotificationRange(start: DateTime(2026, 12, 1))),
      throwsA(isA<ApiException>()),
    );
  });
}
