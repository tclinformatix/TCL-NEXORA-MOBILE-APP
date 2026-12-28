import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/nexoraAi/nexora_ai_models.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_repository.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_stream.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';

import '../helpers/fake_server.dart';
import '../helpers/repository_harness.dart';

const _root = '/nexora-ai';

const _thread = {'id': 'c1', 'title': 'Payslips', 'message_count': 2};

const _file = {
  'id': 'f1',
  'original_name': 'notes.txt',
  'content_type': 'text/plain',
  'size_bytes': 5,
};

class _Downloads extends Fake implements DownloadManager {
  final opened = <(String, String)>[];

  @override
  Future<void> openRemoteFile({
    required String url,
    required String fileName,
    Map<String, dynamic>? headers,
  }) async => opened.add((url, fileName));
}

/// A server-sent-events answer holding [events] in order.
FakeResponse _events(List<(String, Map<String, Object?>)> events) =>
    FakeResponse(
      200,
      [
        for (final (name, data) in events)
          'event: $name\ndata: ${jsonEncode(data)}\n\n',
      ].join(),
      const {'content-type': 'text/event-stream'},
    );

Matcher _refusal({
  int status = 400,
  String message = 'Server says no',
  int? retryAfter,
}) => throwsA(
  isA<NexoraAiException>()
      .having((e) => e.statusCode, 'statusCode', status)
      .having((e) => e.message, 'message', message)
      .having((e) => e.retryAfter, 'retryAfter', retryAfter),
);

void main() {
  testRepository<NexoraAiRepository>(
    (api) => NexoraAiRepository(apiService: api),
    [
      ApiCase(
        'listConversations reads a page',
        (repo) => repo.listConversations(page: 2),
        method: 'GET',
        path: '$_root/conversations/?page=2',
        backend: BackendSource.ai,
        ok: const {
          'results': [_thread],
          'next': 'more',
        },
        expect: (result) {
          final page = result! as NexoraAiConversationPage;
          expect(page.results.single.title, 'Payslips');
          expect(page.hasNext, isTrue);
        },
      ),
      ApiCase(
        'createConversation starts a thread',
        (repo) => repo.createConversation(),
        method: 'POST',
        path: '$_root/conversations/',
        backend: BackendSource.ai,
        ok: _thread,
        okStatus: 201,
        expect: (result) => expect((result! as NexoraAiConversation).id, 'c1'),
      ),
      ApiCase(
        'getConversation reads the messages with it',
        (repo) => repo.getConversation('c1'),
        method: 'GET',
        path: '$_root/conversations/c1/',
        ok: const {..._thread, 'messages': <Object>[]},
        expect: (result) =>
            expect((result! as NexoraAiThread).conversation.id, 'c1'),
      ),
      ApiCase(
        'renameConversation sends the title',
        (repo) => repo.renameConversation('c1', 'Leave'),
        method: 'PATCH',
        path: '$_root/conversations/c1/',
        body: const {'title': 'Leave'},
        ok: _thread,
      ),
      ApiCase(
        'archiveConversation removes it from the list',
        (repo) => repo.archiveConversation('c1'),
        method: 'DELETE',
        path: '$_root/conversations/c1/',
        okStatus: 204,
      ),
      ApiCase(
        'uploadAttachment sends the file for its conversation',
        (repo) => repo.uploadAttachment(
          conversationId: 'c1',
          fileName: 'notes.txt',
          bytes: utf8.encode('hello'),
        ),
        method: 'POST',
        path: '$_root/attachments/',
        body: allOf(
          contains('conversation_id'),
          contains('filename="notes.txt"'),
          contains('hello'),
        ),
        ok: _file,
        okStatus: 201,
        expect: (result) =>
            expect((result! as NexoraAiAttachment).originalName, 'notes.txt'),
      ),
    ],
  );

  group('attachments and replies', () {
    late RepositoryHarness harness;
    late _Downloads downloads;
    late NexoraAiRepository repo;

    setUp(() {
      harness = RepositoryHarness();
      downloads = _Downloads();
      repo = NexoraAiRepository(
        apiService: harness.api,
        downloadManager: downloads,
      );
    });
    tearDown(() => harness.dispose());

    test('openAttachment fetches the file from the AI service', () async {
      await repo.openAttachment(NexoraAiAttachment.fromJson(_file));

      final (url, name) = downloads.opened.single;
      expect(url, endsWith('$_root/attachments/f1/file/'));
      expect(name, 'notes.txt');
    });

    test('openAttachment without a download manager says so', () {
      final bare = NexoraAiRepository(apiService: harness.api);

      expect(
        bare.openAttachment(NexoraAiAttachment.fromJson(_file)),
        throwsStateError,
      );
    });

    test('streamMessage sends the text and yields the events', () async {
      harness.reply = _events([
        ('token', {'text': 'Hi'}),
        ('done', {}),
      ]);

      final events = await repo
          .streamMessage(
            conversationId: 'c1',
            content: 'Hello',
            attachmentIds: ['f1'],
            cancelToken: CancelToken(),
          )
          .toList();

      expect(events.map((e) => e.event), ['token', 'done']);
      expect(harness.last.path, endsWith('$_root/conversations/c1/stream/'));
      expect(harness.last.body, {
        'content': 'Hello',
        'attachment_ids': ['f1'],
      });
      expect(harness.last.headers['Accept'], 'text/event-stream');
    });

    test('a rate-limited message carries how long to wait', () async {
      harness.reply = const FakeResponse(429, {
        'error': 'Slow down',
        'retry_after': 30,
      });

      await expectLater(
        repo.streamMessage(conversationId: 'c1', content: 'Hello'),
        emitsError(
          isA<NexoraAiException>()
              .having((e) => e.message, 'message', 'Slow down')
              .having((e) => e.retryAfter, 'retryAfter', 30),
        ),
      );
    });

    test('the wait is read from the header when the body has none', () async {
      harness.reply = const FakeResponse(429, '', {'retry-after': '12'});

      await expectLater(
        repo.listConversations(),
        _refusal(
          status: 429,
          message: 'Your conversations could not be loaded.',
          retryAfter: 12,
        ),
      );
    });

    test('a refusal that is not JSON gives the fallback sentence', () async {
      harness.reply = const FakeResponse(502, '<html>Bad gateway</html>');

      await expectLater(
        repo.streamMessage(conversationId: 'c1', content: 'Hello').toList(),
        _refusal(
          status: 502,
          message: 'The assistant could not be reached. Please try again.',
        ),
      );
    });

    Stream<NexoraAiStreamEvent> answer() => repo.respondToInteraction(
      conversationId: 'c1',
      interactionId: 'i1',
      optionId: 'confirm',
      values: {'days': 2},
      idempotencyKey: 'k1',
    );

    test('answering a card streams what happens next', () async {
      harness.reply = _events([
        ('interaction_resolved', {'interaction_id': 'i1'}),
      ]);

      final events = await answer().toList();

      expect(events.single.event, 'interaction_resolved');
      expect(
        harness.last.path,
        endsWith('$_root/conversations/c1/interactions/i1/respond/'),
      );
      expect(harness.last.body, {
        'option_id': 'confirm',
        'values': {'days': 2},
        'idempotency_key': 'k1',
      });
    });

    test('a replayed answer in plain JSON becomes the same event', () async {
      harness.reply = const FakeResponse(200, {
        'status': 'completed',
        'outcome': 'Leave applied',
      });

      final event = (await answer().toList()).single;

      expect(event.event, 'interaction_resolved');
      expect(event.data, {
        'interaction_id': 'i1',
        'status': 'completed',
        'outcome': 'Leave applied',
      });
    });

    test('an empty replay still resolves the card as answered', () async {
      harness.reply = const FakeResponse(200, '');

      final event = (await answer().toList()).single;

      expect(event.data, {'interaction_id': 'i1', 'status': 'answered'});
    });

    test('a refused answer says nothing was changed', () async {
      harness.reply = const FakeResponse(409, <String, dynamic>{});

      await expectLater(
        answer().toList(),
        _refusal(
          status: 409,
          message:
              'That could not be completed, and nothing was changed. '
              'Please try again.',
        ),
      );
    });
  });
}
