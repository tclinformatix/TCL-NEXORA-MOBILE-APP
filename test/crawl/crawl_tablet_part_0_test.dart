@Tags(['smoke'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'page_crawler.dart';

void main() => crawlPages(shard: 0, shards: 4, tablet: true);
