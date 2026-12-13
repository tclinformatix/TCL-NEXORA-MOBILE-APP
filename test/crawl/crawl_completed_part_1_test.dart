import 'page_crawler.dart';

void main() => crawlPages(
  shard: 1,
  shards: 3,
  forms: true,
  state: 'completed',
  answers: recordState('COMPLETED', flag: false),
);
