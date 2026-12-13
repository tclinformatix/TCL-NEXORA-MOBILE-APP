import 'dart:async';


import '../../models/notifications/notification_models.dart';
import '../../repositories/notification_repository.dart';
import '../../services/push/push_payload.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Which of the user's notifications a list shows.
enum NotificationFilter { all, unread }

/// What one filter's list holds, and where it has got to.
class NotificationFeed {
  final List<AppNotification> items;
  final DataUiStatus status;
  final String? error;
  final int page;
  final bool hasMore;
  final bool loadingMore;

  const NotificationFeed({
    this.items = const [],
    this.status = DataUiStatus.initial,
    this.error,
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
  });

  NotificationFeed copyWith({
    List<AppNotification>? items,
    DataUiStatus? status,
    String? error,
    bool clearError = false,
    int? page,
    bool? hasMore,
    bool? loadingMore,
  }) => NotificationFeed(
    items: items ?? this.items,
    status: status ?? this.status,
    error: clearError ? null : error ?? this.error,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// The signed-in user's notifications: the bell's unread count and the two
/// lists (all, unread) the notifications screen shows.
///
/// The server is the record; this keeps what has been read of it. A change made
/// here (read, read all) is applied to what is on screen at once and sent to the
/// server, and the unread count is asked for again afterwards, so the two agree
/// even when another device read something meanwhile. An answer that arrives
/// after a newer request was made is dropped.
///
/// Two things tell it a notification has arrived while the app is open: the
/// system push ([pushes]) and the live socket ([live]). Either may be missing or
/// late, so each is acted on, and the unread count is always settled by asking
/// the server afterwards.
class NotificationsProvider extends SafeChangeNotifier {
  final NotificationRepository _repository;
  StreamSubscription<PushPayload>? _pushSub;
  StreamSubscription<Map<String, dynamic>>? _liveSub;

  NotificationRange _range = NotificationRange();

  final Map<NotificationFilter, NotificationFeed> _feeds = {
    for (final filter in NotificationFilter.values)
      filter: const NotificationFeed(),
  };
  final Map<NotificationFilter, int> _generation = {
    for (final filter in NotificationFilter.values) filter: 0,
  };

  /// Records this session marked read. A list the server answered before the
  /// mark reached it (a refresh that raced a tap on a tray notification) would
  /// show them unread again; they stay read. Nothing is ever marked unread, so
  /// they never need forgetting, and a new session starts empty.
  final Set<int> _readHere = {};

  int _unreadCount = 0;
  int _countGeneration = 0;
  bool _disposed = false;

  /// [pushes] is every notification that reaches the open app; each one moves
  /// the count and refreshes the lists already loaded.
  ///
  /// [live] is what the live socket sends (`LiveSocket.messages`): the unread
  /// count on every connect, and each new notification as it is created.
  NotificationsProvider({
    required NotificationRepository repository,
    Stream<PushPayload>? pushes,
    Stream<Map<String, dynamic>>? live,
  }) : _repository = repository {
    _pushSub = pushes?.listen(_onPush);
    _liveSub = live?.listen(_onLive);
  }

  int get unreadCount => _unreadCount;

  /// The days both lists are narrowed to (empty: no narrowing).
  NotificationRange get range => _range;

  NotificationFeed feed(NotificationFilter filter) => _feeds[filter]!;

  @override
  void dispose() {
    _disposed = true;
    _pushSub?.cancel();
    _liveSub?.cancel();
    super.dispose();
  }

  /// Narrows both lists to [range]. What was loaded is dropped, since it was
  /// read for another range; the list on screen is to be read again with
  /// [load].
  void setRange(NotificationRange range) {
    if (range == _range) return;
    _range = range;
    for (final filter in NotificationFilter.values) {
      _next(filter);
      _feeds[filter] = const NotificationFeed();
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  /// A new request for [filter]; an answer to an older one is ignored.
  int _next(NotificationFilter filter) =>
      _generation[filter] = _generation[filter]! + 1;

  void _set(NotificationFilter filter, NotificationFeed feed) {
    _feeds[filter] = feed;
    notifyListeners();
  }

  void _onPush(PushPayload payload) {
    unawaited(loadUnreadCount());
    _refreshLoaded();
  }

  /// Reads again every list that has been read before, keeping what is shown.
  void _refreshLoaded() {
    for (final filter in NotificationFilter.values) {
      if (feed(filter).status == DataUiStatus.loaded ||
          feed(filter).status == DataUiStatus.empty) {
        unawaited(load(filter, silent: true));
      }
    }
  }

  void _onLive(Map<String, dynamic> message) {
    switch (message['type']) {
      case 'initial':
        // Sent on every connect, so also after a drop or a trip to the
        // background: whatever was missed meanwhile is caught up here.
        final body = message['notifications'];
        final unread = body is Map ? body['unread_count'] : null;
        if (unread is num) {
          _countGeneration++;
          _unreadCount = unread.toInt();
          notifyListeners();
        }
        _refreshLoaded();
      case 'new_notification':
        final row = message['notification'];
        if (row is Map) _onArrived(AppNotification.fromJson(row.cast()));
    }
  }

  /// One notification was just sent to this user: it goes on top of the lists
  /// it belongs in, and the bell moves at once. The server's count follows, so
  /// a push that got here first cannot leave it one too high.
  void _onArrived(AppNotification arrived) {
    if (arrived.id == 0) return;
    final item = _readHere.contains(arrived.id) && !arrived.read
        ? arrived.copyWith(read: true)
        : arrived;
    final known = _feeds.values.any(
      (feed) => feed.items.any((other) => other.id == item.id),
    );
    if (!known && !item.read) _unreadCount++;
    for (final filter in NotificationFilter.values) {
      final current = feed(filter);
      final loaded =
          current.status == DataUiStatus.loaded ||
          current.status == DataUiStatus.empty;
      final belongs =
          (filter == NotificationFilter.all || !item.read) &&
          _range.contains(item.createdAt);
      if (!loaded || !belongs) continue;
      if (current.items.any((other) => other.id == item.id)) continue;
      _feeds[filter] = current.copyWith(
        items: [item, ...current.items],
        status: DataUiStatus.loaded,
      );
    }
    notifyListeners();
    unawaited(loadUnreadCount());
  }

  /// The count behind the bell. A failure keeps the number already shown.
  Future<void> loadUnreadCount() async {
    final generation = ++_countGeneration;
    try {
      final count = await _repository.fetchUnreadCount();
      if (generation != _countGeneration) return;
      _unreadCount = count;
      notifyListeners();
    } on Object {
      // The bell is a hint; the screen reports a failure of its own.
    }
  }

  /// Reads the first page of [filter]. A [silent] refresh keeps what is on
  /// screen instead of replacing it with a loader, and a failure of it stays
  /// unreported.
  Future<void> load(NotificationFilter filter, {bool silent = false}) async {
    final generation = _next(filter);
    final before = feed(filter);
    if (!silent || before.items.isEmpty) {
      _set(
        filter,
        before.copyWith(
          status: DataUiStatus.loading,
          clearError: true,
          loadingMore: false,
        ),
      );
    }
    final range = _range;
    try {
      final page = await _repository.fetchPage(
        unreadOnly: filter == NotificationFilter.unread,
        range: range,
      );
      if (generation != _generation[filter]) return;
      final items = _reconciled(filter, page.items);
      _set(
        filter,
        NotificationFeed(
          items: items,
          status: items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded,
          page: page.page,
          hasMore: page.hasMore,
        ),
      );
      // Narrowed to some days, the unread list is not the bell's count.
      if (filter == NotificationFilter.unread && range.isEmpty) {
        final stale = page.items.length - items.length;
        _unreadCount = (page.count - stale).clamp(0, 1 << 30);
        notifyListeners();
      }
    } on Object catch (error) {
      if (generation != _generation[filter]) return;
      if (silent && before.items.isNotEmpty) {
        _set(filter, before);
        return;
      }
      _set(
        filter,
        before.copyWith(
          status: DataUiStatus.error,
          error: _messageOf(error),
          loadingMore: false,
        ),
      );
    }
  }

  /// The next page of [filter], when there is one and none is on its way.
  Future<void> loadMore(NotificationFilter filter) async {
    final before = feed(filter);
    if (!before.hasMore ||
        before.loadingMore ||
        before.status != DataUiStatus.loaded) {
      return;
    }
    final generation = _next(filter);
    _set(filter, before.copyWith(loadingMore: true));
    try {
      final page = await _repository.fetchPage(
        page: before.page + 1,
        unreadOnly: filter == NotificationFilter.unread,
        range: _range,
      );
      if (generation != _generation[filter]) return;
      // A notification that arrived meanwhile shifts the pages: skip repeats.
      final known = {for (final item in before.items) item.id};
      _set(
        filter,
        before.copyWith(
          items: [
            ...before.items,
            for (final item in _reconciled(filter, page.items))
              if (!known.contains(item.id)) item,
          ],
          page: page.page,
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } on Object {
      if (generation != _generation[filter]) return;
      // The same call again once the reader scrolls to the end.
      _set(filter, before.copyWith(loadingMore: false));
    }
  }

  /// Marks [item] read on screen and on the server. False when the server
  /// refused it; the item is then unread again.
  Future<bool> markRead(AppNotification item) => markReadIds([item.id]);

  /// Marks the records with these ids read, wherever they are listed.
  Future<bool> markReadIds(List<int> ids) async {
    final snapshot = Map.of(_feeds);
    final wasUnread = <int>{};
    for (final feed in _feeds.values) {
      for (final item in feed.items) {
        if (!item.read && ids.contains(item.id)) wasUnread.add(item.id);
      }
    }
    final added = ids.where(_readHere.add).toList();
    _applyRead(ids.toSet());
    try {
      await _repository.markRead(ids);
      unawaited(loadUnreadCount());
      return true;
    } on Object {
      _readHere.removeAll(added);
      _feeds
        ..clear()
        ..addAll(snapshot);
      _unreadCount += wasUnread.length;
      notifyListeners();
      return false;
    }
  }

  Future<bool> markAllRead() async {
    final snapshot = Map.of(_feeds);
    final before = _unreadCount;
    final added = [
      for (final feed in _feeds.values)
        for (final item in feed.items)
          if (!item.read) item.id,
    ].where(_readHere.add).toList();
    _applyRead(null);
    _unreadCount = 0;
    notifyListeners();
    try {
      await _repository.markRead(const [], all: true);
      unawaited(loadUnreadCount());
      return true;
    } on Object {
      _readHere.removeAll(added);
      _feeds
        ..clear()
        ..addAll(snapshot);
      _unreadCount = before;
      notifyListeners();
      return false;
    }
  }

  /// [items] as the server sent them, less what this session has marked read
  /// since: read in the full list, gone from the unread one.
  List<AppNotification> _reconciled(
    NotificationFilter filter,
    List<AppNotification> items,
  ) => [
    for (final item in items)
      if (item.read || !_readHere.contains(item.id))
        item
      else if (filter != NotificationFilter.unread)
        item.copyWith(read: true),
  ];

  /// Reads [ids] on screen, or everything when null.
  void _applyRead(Set<int>? ids) {
    var newlyRead = 0;
    final seen = <int>{};
    for (final filter in NotificationFilter.values) {
      final current = feed(filter);
      final items = <AppNotification>[];
      for (final item in current.items) {
        final mine = ids == null || ids.contains(item.id);
        if (mine && !item.read && seen.add(item.id)) newlyRead++;
        // The unread list holds only what is unread.
        if (mine && filter == NotificationFilter.unread) continue;
        items.add(mine && !item.read ? item.copyWith(read: true) : item);
      }
      _feeds[filter] = current.copyWith(
        items: items,
        status: items.isEmpty && current.status == DataUiStatus.loaded
            ? DataUiStatus.empty
            : current.status,
      );
    }
    _unreadCount = (_unreadCount - newlyRead).clamp(0, 1 << 30);
    notifyListeners();
  }

  String _messageOf(Object error) => error is ApiException
      ? error.message ?? 'Failed to load notifications'
      : 'Could not reach the server. Check your connection and try again.';
}
