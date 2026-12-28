import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/nexoraAi/nexora_ai_models.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_stream.dart';

Future<List<NexoraAiStreamEvent>> _events(List<List<int>> chunks) =>
    nexoraAiSseEvents(Stream.fromIterable(chunks)).toList();

void main() {
  group('SSE frames', () {
    test('a frame split across chunks waits for its end', () async {
      final body = utf8.encode(
        'event: start\ndata: {"message_id": "m1"}\n\n'
        'event: delta\ndata: {"text": "Hel"}\n\n'
        'event: delta\ndata: {"text": "lo"}\n\n'
        'event: done\ndata: {}\n\n',
      );
      // Cut every 7 bytes, so frames and lines break anywhere.
      final chunks = [
        for (var i = 0; i < body.length; i += 7)
          body.sublist(i, i + 7 > body.length ? body.length : i + 7),
      ];
      final events = await _events(chunks);
      expect(
        [for (final e in events) e.event],
        ['start', 'delta', 'delta', 'done'],
      );
      expect(events[1].data['text'], 'Hel');
      expect(events.first.data['message_id'], 'm1');
    });

    test('a character split across chunks is kept whole', () async {
      final body = utf8.encode(
        'event: delta\ndata: {"text": "৳ 5,000 — ok"}\n\n',
      );
      final cut = body.indexOf(0xA7); // inside the three bytes of ৳
      final events = await _events([body.sublist(0, cut), body.sublist(cut)]);
      expect(events.single.data['text'], '৳ 5,000 — ok');
    });

    test('CRLF frames and frames without JSON', () async {
      final events = await _events([
        utf8.encode(
          ': keep-alive\r\n\r\nevent: done\r\ndata: {}\r\n\r\ndata: not json\n\n',
        ),
      ]);
      expect([for (final e in events) e.event], ['done']);
    });
  });

  group('error messages', () {
    test('error, detail or message win', () {
      expect(nexoraAiErrorMessage({'detail': 'No.'}, 'x'), 'No.');
      expect(nexoraAiErrorMessage({'error': ' Too fast. '}, 'x'), 'Too fast.');
    });

    test('a serializer error names its field', () {
      expect(
        nexoraAiErrorMessage({
          'non_field_errors': ['Send some text or at least one attachment.'],
          'title': ['Too long.'],
        }, 'x'),
        'Send some text or at least one attachment.; title: Too long.',
      );
    });

    test('nothing readable falls back', () {
      expect(nexoraAiErrorMessage(null, 'Fallback'), 'Fallback');
      expect(nexoraAiErrorMessage({}, 'Fallback'), 'Fallback');
    });

    test('a wait reads as minutes and hours', () {
      expect(nexoraAiFormatWait(45), '45s');
      expect(nexoraAiFormatWait(185), '3m 05s');
      expect(nexoraAiFormatWait(7800), '2h 10m');
    });
  });

  test('only findings worth drawing are shown', () {
    final findings = NexoraAiFinding.listFrom([
      {'tool': 'a', 'show': false, 'text': 'said already'},
      {
        'tool': 'b',
        'text': 'fallback',
        'display': {
          'title': 'Pending',
          'columns': ['Employee', 'Days'],
          'align': ['left', 'right'],
          'rows': [
            ['Rahim', 3],
          ],
        },
      },
      {'tool': 'c', 'text': '  '},
      {'tool': 'd', 'text': 'Plain text'},
    ]);
    final visible = nexoraAiVisibleFindings(findings);
    expect([for (final f in visible) f.tool], ['b', 'd']);
    expect(visible.first.isTable, isTrue);
    expect(visible.first.display!.rows.single, ['Rahim', '3']);
    expect(visible.first.display!.isRightAligned(1), isTrue);
  });

  test('only relative links are kept', () {
    final references = NexoraAiReference.listFrom([
      {'label': 'Mine', 'href': '/leave-management/my-leave-requests/4'},
      {'label': 'Away', 'href': 'https://example.com/x'},
      {'label': 'Protocol-relative', 'href': '//example.com/x'},
    ]);
    expect([for (final r in references) r.label], ['Mine']);
  });

  group('a closed card', () {
    NexoraAiInteraction card(String status, [String? outcome]) =>
        NexoraAiInteraction(
          id: 'c',
          kind: 'confirm',
          payload: const NexoraAiCardPayload(),
          status: status,
          outcome: outcome,
          isOpen: false,
        );

    test('reads its outcome before its status', () {
      expect(
        nexoraAiSettledLabel(card('answered', 'failed')),
        'This did not go through — nothing was changed.',
      );
      expect(nexoraAiSettledLabel(card('answered', 'answered')), 'Answered.');
      expect(nexoraAiSettledLabel(card('answered', 'done')), 'Confirmed.');
      expect(
        nexoraAiSettledLabel(card('cancelled')),
        'Declined — nothing was changed.',
      );
      expect(
        nexoraAiSettledLabel(card('expired')),
        'This expired before it was confirmed.',
      );
      expect(
        nexoraAiSettledLabel(card('superseded')),
        'Replaced by a newer request.',
      );
    });
  });

  test('a stored thread parses into the shape a live reply builds', () {
    final thread = NexoraAiThread.fromJson({
      'id': 'conv-1',
      'title': 'Leave',
      'title_source': 'auto',
      'message_count': 2,
      'messages': [
        {
          'id': 'u1',
          'role': 'user',
          'content': 'Apply for leave',
          'status': 'complete',
          'attachments': [
            {
              'id': 'a1',
              'original_name': 'note.pdf',
              'content_type': 'application/pdf',
              'size_bytes': 2048,
            },
          ],
          'blocks': null,
          'interactions': [],
        },
        {
          'id': 'a1',
          'role': 'assistant',
          'content': 'Here is the request.',
          'status': 'complete',
          'blocks': {
            'facts': [
              {'label': 'Days', 'value': '3'},
            ],
            'assumed': ['leave type'],
          },
          'interactions': [
            {
              'id': 'i1',
              'kind': 'multi_choice',
              'status': 'pending',
              'is_open': true,
              'outcome': null,
              'payload': {
                'kind': 'multi_choice',
                'title': 'Approve which?',
                'options': [
                  {'id': 'line_7', 'label': 'Item 7', 'role': 'pick'},
                  {
                    'id': 'approve',
                    'label': 'Approve',
                    'variant': 'primary',
                    'role': 'action',
                  },
                  {'id': 'decline', 'label': 'Cancel'},
                ],
              },
            },
          ],
        },
      ],
    });
    expect(thread.conversation.title, 'Leave');
    expect(thread.messages.first.attachments.single.originalName, 'note.pdf');
    final reply = thread.messages.last;
    expect(reply.blocks.facts.single.value, '3');
    expect(reply.blocks.assumed, ['leave type']);
    final payload = reply.interactions.single.payload;
    expect(payload.isMultiChoice, isTrue);
    expect([for (final o in payload.picks) o.id], ['line_7']);
    expect([for (final o in payload.actions) o.id], ['approve']);
    expect(payload.decline?.label, 'Cancel');
    expect(reply.interactions.single.isOpen, isTrue);
  });
}
