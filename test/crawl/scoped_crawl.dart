// The full crawl, for only the pages being worked on and those tied to them:
//
//   CRAWL_ONLY=uom-conversion,unit-of-measurement \
//     flutter test --enable-vmservice test/crawl/scoped_crawl.dart
//
// A page is taken when its route contains one of the names, and is crawled in
// every way the numbered parts crawl all pages. Not named `_test.dart`, so a
// run of the whole suite does not crawl these pages twice.
//
// Give the names without a leading `/`: Git Bash on Windows rewrites a value
// that starts with one into a file path. A name that matches no page stops the
// run, so a typo cannot pass for a clean crawl.
//
// Enough after a change that stays on those pages. After one to code that other
// pages share (a common widget, an app-wide provider, ApiService, the theme),
// name those pages too, or run the whole of test/crawl.
import 'dart:io';

import 'package:nexora/routes/app_routes.dart';

import 'page_crawler.dart';

void main() {
  final only = [
    for (final name in (Platform.environment['CRAWL_ONLY'] ?? '').split(','))
      if (name.trim().isNotEmpty) name.trim(),
  ];
  if (only.isEmpty) {
    throw StateError('Name the pages to crawl in CRAWL_ONLY.');
  }
  for (final name in only) {
    if (!AppRoutes.routes.keys.any((route) => route.contains(name))) {
      throw StateError('No page has "$name" in its route.');
    }
  }

  void crawl({
    bool tablet = false,
    bool forms = false,
    String? state,
    bool flag = false,
  }) => crawlPages(
    shard: 0,
    shards: 1,
    only: only,
    tablet: tablet,
    forms: forms,
    state: state?.toLowerCase(),
    answers: state == null ? null : recordState(state, flag: flag),
  );

  crawl();
  crawl(tablet: true);
  crawl(forms: true);
  crawl(forms: true, state: 'DRAFT', flag: true);
  crawl(forms: true, state: 'APPROVED', flag: true);
  crawl(forms: true, state: 'REJECTED');
  crawl(forms: true, state: 'COMPLETED');
}
