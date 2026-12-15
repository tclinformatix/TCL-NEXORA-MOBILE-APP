import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/common/paged_list.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

/// A server with [total] rows, answering when told to.
class _Server {
  int total = 70;
  Object? nextError;
  Completer<void>? gate;
  int shift = 0;

  /// The most rows in one answer.
  int cap = 1000;
  final calls = <({int page, int size, CancelToken cancel})>[];

  Future<PageResult<int>> fetch(int page, int size, CancelToken cancel) async {
    calls.add((page: page, size: size, cancel: cancel));
    final error = nextError;
    nextError = null;
    size = size.clamp(1, cap);
    final rows = [
      for (var i = (page - 1) * size; i < page * size && i < total; i++)
        i - shift,
    ];
    await gate?.future;
    if (error != null) throw error;
    return (items: rows, count: total, totalPages: (total / size).ceil());
  }
}

void main() {
  late _Server server;
  late PagedList<int> list;
  late int notified;

  setUp(() {
    server = _Server();
    notified = 0;
    list = PagedList<int>(
      fetch: server.fetch,
      idOf: (i) => i,
      notify: () => notified++,
      failure: 'Failed to load numbers',
    );
  });

  test('pages are added until every row is there', () async {
    await list.refresh();
    expect(list.status, DataUiStatus.loaded);
    expect(list.items, hasLength(30));
    expect(list.count, 70);
    expect(list.hasMore, isTrue);

    await list.loadMore();
    await list.loadMore();
    expect(list.items, List.generate(70, (i) => i));
    expect(list.hasMore, isFalse);

    await list.loadMore();
    expect(server.calls.map((c) => c.page), [1, 2, 3]);
  });

  test('one read at a time', () async {
    await list.refresh();
    server.gate = Completer();
    final first = list.loadMore();
    await list.loadMore();
    expect(list.isLoadingMore, isTrue);
    server.gate!.complete();
    await first;
    expect(list.isLoadingMore, isFalse);
    expect(server.calls, hasLength(2));
    expect(list.items, hasLength(60));
  });

  test('a failed page waits for retry and keeps the rows', () async {
    await list.refresh();
    server.nextError = ApiException(statusCode: 500, message: 'Busy');
    await list.loadMore();
    expect(list.moreError, 'Busy');
    expect(list.items, hasLength(30));

    await list.loadMore();
    expect(server.calls, hasLength(2));

    await list.retryMore();
    expect(list.moreError, isNull);
    expect(list.items, hasLength(60));
  });

  test('a failed first page says why', () async {
    server.nextError = ApiException(statusCode: 400);
    await list.refresh();
    expect(list.status, DataUiStatus.error);
    expect(list.error, 'Failed to load numbers');

    server.nextError = StateError('offline');
    await list.refresh();
    expect(list.error, startsWith('Network error'));
  });

  test('a late answer never overwrites a newer list', () async {
    final slow = server.gate = Completer();
    final old = list.refresh();
    server
      ..gate = null
      ..total = 2;
    await list.refresh();
    expect(server.calls.first.cancel.isCancelled, isTrue);

    slow.complete();
    await old;
    expect(list.items, [0, 1]);
    expect(list.status, DataUiStatus.loaded);
  });

  test('a late next page is dropped when the filters change', () async {
    await list.refresh();
    final slow = server.gate = Completer();
    final more = list.loadMore();
    server.gate = null;
    await list.refresh();
    slow.complete();
    await more;
    expect(list.items, hasLength(30));
    expect(list.isLoadingMore, isFalse);

    await list.loadMore();
    expect(list.items, hasLength(60));
  });

  test('a silent refresh reads again all that was loaded', () async {
    await list.refresh();
    await list.loadMore();
    server.gate = Completer();
    final refresh = list.refresh(silent: true);
    expect(list.status, DataUiStatus.loaded);
    expect(list.items, hasLength(60));

    server.total = 69;
    server.gate!.complete();
    await refresh;
    expect(server.calls.last.size, 60);
    expect(list.items, hasLength(60));
    expect(list.hasMore, isTrue);

    await list.loadMore();
    expect(server.calls.last.page, 3);
    expect(list.items, List.generate(69, (i) => i));
  });

  test('a refresh the server caps goes on where the answer ended', () async {
    server
      ..total = 150
      ..cap = 100;
    await list.refresh();
    for (var i = 0; i < 3; i++) {
      await list.loadMore();
    }
    expect(list.items, hasLength(120));

    await list.refresh(silent: true);
    expect(list.items, hasLength(100));
    await list.loadMore();
    await list.loadMore();
    expect(list.items, List.generate(150, (i) => i));
    expect(list.hasMore, isFalse);
  });

  test('a row pushed to the next page is not shown twice', () async {
    await list.refresh();
    server.shift = 1;
    await list.loadMore();
    expect(list.items.toSet(), hasLength(list.items.length));
    expect(list.items.last, 58);
  });

  test('no rows', () async {
    server.total = 0;
    await list.refresh();
    expect(list.status, DataUiStatus.empty);
    expect(list.hasMore, isFalse);
  });

  test('reset stops the read and forgets the rows', () async {
    await list.refresh();
    server.gate = Completer();
    final more = list.loadMore();
    list.reset();
    final before = notified;
    server.gate!.complete();
    await more;
    expect(notified, before);
    expect(list.items, isEmpty);
    expect(list.status, DataUiStatus.initial);
    expect(server.calls.last.cancel.isCancelled, isTrue);
  });
}
