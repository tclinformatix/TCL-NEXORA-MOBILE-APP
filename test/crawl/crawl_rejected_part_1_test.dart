import 'page_crawler.dart';

void main() => crawlPages(
  shard: 1,
  shards: 3,
  forms: true,
  state: 'rejected',
  answers: recordState('REJECTED', flag: false),
);
