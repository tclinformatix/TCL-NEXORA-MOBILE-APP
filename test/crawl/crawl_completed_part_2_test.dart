import 'page_crawler.dart';

void main() => crawlPages(
  shard: 2,
  shards: 3,
  forms: true,
  state: 'completed',
  answers: recordState('COMPLETED', flag: false),
);
