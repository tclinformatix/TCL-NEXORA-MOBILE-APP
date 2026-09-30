import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/leaveManagementProviders/paged_option_list.dart';

UtilsPaginatedList<String> _page(List<String> items, {String? next}) =>
    UtilsPaginatedList<String>(count: items.length, next: next, results: items);

void main() {
  late PagedOptionList<String> list;
  late int notifications;

  setUp(() {
    list = PagedOptionList<String>();
    notifications = 0;
  });

  void notify() => notifications++;

  test('search replaces the list and remembers the query', () async {
    list.setPage(_page(['a', 'b']));

    await list.search('  z ', (search, params) async {
      expect(search, 'z');
      expect(params, isNull);
      return _page(['z1']);
    }, notify);

    expect(list.items, ['z1']);
    expect(list.searchText, 'z');
    expect(notifications, 1);
  });

  test('an empty query searches with null', () async {
    String? seen = 'unset';
    await list.search('   ', (search, params) async {
      seen = search;
      return _page(['a']);
    }, notify);

    expect(seen, isNull);
  });

  test('a failed search keeps what was already shown', () async {
    list.setPage(_page(['a']));

    await list.search('x', (search, params) async => null, notify);

    expect(list.items, ['a']);
    expect(notifications, 0);
  });

  test('a slower earlier search cannot overwrite a newer one', () async {
    final first = Completer<UtilsPaginatedList<String>?>();

    final firstSearch = list.search('a', (_, __) => first.future, notify);
    await list.search('ab', (_, __) async => _page(['newer']), notify);
    first.complete(_page(['older']));
    await firstSearch;

    expect(list.items, ['newer']);
  });

  test('load more appends the next page using its cursor params', () async {
    list.setPage(_page(['a'], next: 'https://x.test/u/?location=true&page=2'));
    Map<String, dynamic>? seenParams;

    await list.loadMore((search, params) async {
      seenParams = params;
      return _page(['b']);
    }, notify);

    expect(seenParams?['page'], '2');
    expect(list.items, ['a', 'b']);
    expect(list.hasMore, isFalse);
    expect(list.isLoadingMore, isFalse);
  });

  test('load more does nothing without a next page', () async {
    list.setPage(_page(['a']));
    var called = false;

    await list.loadMore((_, __) async {
      called = true;
      return _page(['b']);
    }, notify);

    expect(called, isFalse);
    expect(list.items, ['a']);
  });

  test('load more is not re-entered while one is in flight', () async {
    list.setPage(_page(['a'], next: 'https://x.test/u/?page=2'));
    final gate = Completer<UtilsPaginatedList<String>?>();
    var calls = 0;

    final first = list.loadMore((_, __) {
      calls++;
      return gate.future;
    }, notify);
    await list.loadMore((_, __) async {
      calls++;
      return _page(['dup']);
    }, notify);
    gate.complete(_page(['b']));
    await first;

    expect(calls, 1);
    expect(list.items, ['a', 'b']);
  });

  test('a page that arrives after a reset is discarded', () async {
    list.setPage(_page(['a'], next: 'https://x.test/u/?page=2'));
    final gate = Completer<UtilsPaginatedList<String>?>();

    final pending = list.loadMore((_, __) => gate.future, notify);
    list.reset();
    gate.complete(_page(['stale']));
    await pending;

    expect(list.items, isEmpty);
    expect(list.isLoadingMore, isFalse);
  });

  test('a failed load more leaves the list and clears the flag', () async {
    list.setPage(_page(['a'], next: 'https://x.test/u/?page=2'));

    await list.loadMore((_, __) async => null, notify);

    expect(list.items, ['a']);
    expect(list.isLoadingMore, isFalse);
    expect(list.hasMore, isTrue);
  });
}
