import 'page_crawler.dart';

void main() => crawlPages(
  shard: 0,
  shards: 3,
  forms: true,
  state: 'approved',
  answers: recordState('APPROVED', flag: true),
);
