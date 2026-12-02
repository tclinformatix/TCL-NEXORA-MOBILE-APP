import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/notifications/notification_models.dart';
import 'package:nexora/repositories/notification_repository.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_exception.dart';

/// The device theme without the storage the real one reads at start.
class FakeThemeProvider extends ChangeNotifier implements ThemeProvider {
  bool dark = false;

  @override
  bool get isDarkMode => dark;

  @override
  void toggleTheme(bool isOn) {
    dark = isOn;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AppNotification fakeNotification(
  int id, {
  String? title,
  bool read = false,
  NotificationKind kind = NotificationKind.info,
  String? link,
  DateTime? createdAt,
  String? company,
}) => AppNotification(
  id: id,
  notificationId: 'uuid-$id',
  kind: kind,
  title: title ?? 'Notification $id',
  description: 'About notification $id',
  link: link,
  companyName: company,
  read: read,
  createdAt:
      createdAt ?? DateTime(2026, 12, 15, 9, 0).subtract(Duration(hours: id)),
);

/// A server holding [items], newest first, answering in pages of [perPage].
class FakeNotificationRepository extends Fake
    implements NotificationRepository {
  List<AppNotification> items;
  int perPage;

  /// Every call, as `fetch:<page>:<unread>`, `count`, `read:<ids>`, `read:all`.
  final List<String> calls = [];
  bool failing = false;
  bool failMarking = false;

  /// While set, a page read waits for it: for answers that arrive out of order.
  Completer<void>? gate;

  FakeNotificationRepository({this.items = const [], this.perPage = 20});

  Iterable<AppNotification> _scope(bool unreadOnly, NotificationRange? range) =>
      items.where(
        (item) =>
            (!unreadOnly || !item.read) &&
            (range == null || range.contains(item.createdAt)),
      );

  @override
  Future<NotificationPage> fetchPage({
    int page = 1,
    bool unreadOnly = false,
    int size = NotificationRepository.pageSize,
    NotificationRange? range,
  }) async {
    final days = range == null || range.isEmpty
        ? ''
        : ':${range.start == null ? '' : NotificationRange.apiDate(range.start!)}'
              '..${range.end == null ? '' : NotificationRange.apiDate(range.end!)}';
    calls.add('fetch:$page:${unreadOnly ? 'unread' : 'all'}$days');
    final wait = gate;
    if (wait != null) await wait.future;
    if (failing) throw ApiException(statusCode: 500, message: 'Server is down');
    final scope = _scope(unreadOnly, range).toList();
    final start = (page - 1) * perPage;
    return NotificationPage(
      items: scope.skip(start).take(perPage).toList(),
      count: scope.length,
      page: page,
      totalPages: (scope.length / perPage).ceil().clamp(1, 1 << 20),
    );
  }

  @override
  Future<int> fetchUnreadCount() async {
    calls.add('count');
    if (failing) throw ApiException(statusCode: 500, message: 'Server is down');
    return items.where((item) => !item.read).length;
  }

  @override
  Future<void> markRead(List<int> ids, {bool all = false}) async {
    calls.add(all ? 'read:all' : 'read:${ids.join(',')}');
    if (failMarking) throw ApiException(statusCode: 500, message: 'No');
    items = [
      for (final item in items)
        all || ids.contains(item.id) ? item.copyWith(read: true) : item,
    ];
  }
}
