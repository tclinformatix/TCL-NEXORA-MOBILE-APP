import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/nexoraAi/nexora_ai_models.dart';
import 'package:nexora/providers/nexoraAiProviders/nexora_ai_provider.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_repository.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_stream.dart';
import 'package:nexora/screens/nexoraAi/nexora_ai_screen.dart';
import 'package:nexora/screens/nexoraAi/utils/nexora_ai_blocks.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

class _FakeRepository extends Fake implements NexoraAiRepository {
  final List<NexoraAiConversation> conversations = [];
  final Map<String, NexoraAiThread> threads = {};
  final List<String> sent = [];
  final List<Map<String, dynamic>> answers = [];
  StreamController<NexoraAiStreamEvent>? live;
  Object? refuse;
  int created = 0;

  StreamController<NexoraAiStreamEvent> _open(CancelToken? token) {
    final controller = StreamController<NexoraAiStreamEvent>();
    token?.whenCancel.then((_) => controller.close());
    return live = controller;
  }

  void emit(String event, [Map<String, dynamic> data = const {}]) =>
      live!.add(NexoraAiStreamEvent(event, data));

  /// Ends the reply the way the server does: `done`, then the body closes.
  void finish() {
    live!
      ..add(const NexoraAiStreamEvent('done', {}))
      ..close();
  }

  @override
  Future<NexoraAiConversationPage> listConversations({int page = 1}) async =>
      NexoraAiConversationPage(results: List.of(conversations));

  @override
  Future<NexoraAiConversation> createConversation() async {
    created++;
    return NexoraAiConversation(id: 'conv-$created');
  }

  @override
  Future<NexoraAiThread> getConversation(String id) async => threads[id]!;

  final List<(String, String)> renamed = [];

  @override
  Future<NexoraAiConversation> renameConversation(
    String id,
    String title,
  ) async {
    renamed.add((id, title));
    return conversations
        .firstWhere((conversation) => conversation.id == id)
        .copyWith(title: title);
  }

  @override
  Stream<NexoraAiStreamEvent> streamMessage({
    required String conversationId,
    required String content,
    List<String> attachmentIds = const [],
    CancelToken? cancelToken,
  }) {
    sent.add(content);
    final refused = refuse;
    if (refused != null) return Stream.error(refused);
    return _open(cancelToken).stream;
  }

  @override
  Stream<NexoraAiStreamEvent> respondToInteraction({
    required String conversationId,
    required String interactionId,
    required String optionId,
    Map<String, dynamic> values = const {},
    required String idempotencyKey,
    CancelToken? cancelToken,
  }) {
    answers.add({
      'interaction': interactionId,
      'option': optionId,
      'values': values,
      'key': idempotencyKey,
    });
    return _open(cancelToken).stream;
  }
}

Map<String, dynamic> _card({
  String id = 'card-1',
  String kind = 'confirm',
  List<Map<String, dynamic>> fields = const [],
  List<Map<String, dynamic>>? options,
}) => {
  'id': id,
  'kind': kind,
  'title': 'Apply for annual leave?',
  'summary': 'Three days from Sunday.',
  'facts': [
    {'label': 'Days', 'value': '3', 'emphasis': true},
  ],
  'warnings': ['This exceeds your balance'],
  'fields': fields,
  'options':
      options ??
      [
        {
          'id': 'submit',
          'label': 'Submit',
          'variant': 'primary',
          'role': 'action',
        },
        {'id': 'decline', 'label': 'Not now'},
      ],
};

void main() {
  late _FakeRepository repository;
  late NexoraAiProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = NexoraAiProvider(repository: repository);
  });

  Future<void> pumpChat(WidgetTester tester, {bool allowed = true}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChangeNotifierProvider.value(
          value: provider,
          child: NexoraAiScreen(checkAccess: (_) async => allowed),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Unmounts the screen, so its animations and timers stop with the test.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await frames(tester);
  }

  testWidgets('without the feature there is no chat', (tester) async {
    await pumpChat(tester, allowed: false);
    expect(find.byType(NoPermissionDialog), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await close(tester);
  });

  testWidgets('a new chat offers suggestions that fill the composer', (
    tester,
  ) async {
    await pumpChat(tester);
    expect(find.text('Meet Nexora AI'), findsOneWidget);
    await tester.tap(find.text('How many leave days do I have left?'));
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'How many leave days do I have left?');
    expect(repository.sent, isEmpty);
    await close(tester);
  });

  testWidgets('a reply streams in with its table, figures, links and card', (
    tester,
  ) async {
    await pumpChat(tester);
    await ask(tester, 'Show pending leave');

    expect(repository.created, 1);
    expect(repository.sent, ['Show pending leave']);
    expect(find.text('Show pending leave'), findsOneWidget);
    expect(find.byType(NexoraAiTypingIndicator), findsOneWidget);
    expect(find.text('Thinking…'), findsOneWidget);

    repository
      ..emit('user_message', {'message_id': 'u1'})
      ..emit('start', {'message_id': 'a1'})
      ..emit('delta', {'text': 'You have '})
      ..emit('delta', {'text': '10 requests.'});
    await frames(tester);
    expect(find.text('You have 10 requests.'), findsOneWidget);
    expect(find.byType(NexoraAiTypingIndicator), findsNothing);

    repository
      ..emit('findings', {
        'items': [
          {
            'tool': 'list_leave_requests',
            'display': {
              'title': 'Pending leave requests',
              'columns': ['Employee', 'Days'],
              'align': ['left', 'right'],
              'rows': [
                for (var i = 1; i <= 10; i++) ['Employee $i', '$i'],
              ],
              'notes': ['Totals exclude holidays'],
            },
          },
          {'tool': 'hidden', 'show': false, 'text': 'Repeated in the reply'},
        ],
      })
      ..emit('facts', {
        'items': [
          {'label': 'Pending', 'value': '10'},
        ],
      })
      ..emit('references', {
        'items': [
          {
            'label': 'Leave approvals',
            'href': '/leave-management/employee-leave-management',
          },
        ],
      })
      ..emit('assumed', {
        'fields': ['leave type'],
      })
      ..emit('interaction', _card());
    repository.finish();
    await frames(tester);

    expect(find.text('Pending leave requests'), findsOneWidget);
    expect(find.text('Employee 8'), findsOneWidget);
    expect(find.text('Employee 9'), findsNothing);
    expect(find.text('Repeated in the reply'), findsNothing);
    expect(find.text('Totals exclude holidays'), findsOneWidget);
    expect(find.textContaining('Pending', findRichText: true), findsWidgets);
    expect(find.text('Leave approvals'), findsOneWidget);
    expect(find.text('Assumed: leave type'), findsOneWidget);
    expect(find.text('Apply for annual leave?'), findsOneWidget);
    expect(find.text('This exceeds your balance'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);

    await tester.ensureVisible(find.text('Show all 10 rows'));
    await tester.tap(find.text('Show all 10 rows'));
    await frames(tester);
    expect(find.text('Employee 10'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);

    await tester.ensureVisible(find.text('Submit'));
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await frames(tester);
    expect(repository.answers.single['option'], 'submit');
    expect(repository.answers.single['key'], hasLength(36));
    // Closed at once, so a second tap cannot approve twice.
    expect(find.text('Submit'), findsNothing);

    repository
      ..emit('interaction_resolved', {
        'interaction_id': 'card-1',
        'status': 'answered',
        'outcome': 'done',
      })
      ..emit('start', {'message_id': 'a2'})
      ..emit('delta', {'text': 'Your leave request is in.'});
    repository.finish();
    await frames(tester);
    expect(find.text('Confirmed.'), findsOneWidget);
    expect(find.text('Your leave request is in.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a required field holds the card back; decline does not', (
    tester,
  ) async {
    await pumpChat(tester);
    await ask(tester, 'Apply for leave');
    repository
      ..emit('start', {'message_id': 'a1'})
      ..emit(
        'interaction',
        _card(
          kind: 'input',
          fields: [
            {
              'name': 'reason',
              'label': 'Reason',
              'type': 'textarea',
              'required': true,
            },
          ],
        ),
      );
    repository.finish();
    await frames(tester);

    await tester.ensureVisible(find.text('Submit'));
    await tester.tap(find.text('Submit'));
    await frames(tester);
    expect(find.text('Reason is needed.'), findsOneWidget);
    expect(repository.answers, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextField, 'Reason *'),
      'Family visit',
    );
    await tester.tap(find.text('Submit'));
    await frames(tester);
    expect(repository.answers.single['values'], {'reason': 'Family visit'});
    await close(tester);
  });

  testWidgets('a refused write is not called confirmed', (tester) async {
    await pumpChat(tester);
    await ask(tester, 'Apply for leave');
    repository
      ..emit('start', {'message_id': 'a1'})
      ..emit('interaction', _card());
    repository.finish();
    await frames(tester);
    await tester.ensureVisible(find.text('Submit'));
    await tester.tap(find.text('Submit'));
    await frames(tester);
    repository.emit('interaction_resolved', {
      'interaction_id': 'card-1',
      'status': 'answered',
      'outcome': 'failed',
    });
    await repository.live!.close();
    await frames(tester);
    expect(
      find.text('This did not go through — nothing was changed.'),
      findsOneWidget,
    );
    expect(find.text('Confirmed.'), findsNothing);
    await close(tester);
  });

  testWidgets('a multi-choice card sends what was ticked', (tester) async {
    await pumpChat(tester);
    await ask(tester, 'Approve the pending ones');
    repository
      ..emit('start', {'message_id': 'a1'})
      ..emit(
        'interaction',
        _card(
          kind: 'multi_choice',
          options: [
            {'id': 'line_7', 'label': 'Rahim, 3 days', 'role': 'pick'},
            {'id': 'line_8', 'label': 'Karim, 1 day', 'role': 'pick'},
            {
              'id': 'approve',
              'label': 'Approve',
              'variant': 'primary',
              'role': 'action',
            },
          ],
        ),
      );
    repository.finish();
    await frames(tester);

    await tester.ensureVisible(find.text('Approve'));
    await tester.tap(find.text('Approve'));
    await frames(tester);
    expect(find.text('Tick at least one to continue.'), findsOneWidget);

    await tester.tap(find.text('Karim, 1 day'));
    await tester.pump();
    await tester.tap(find.text('Approve'));
    await frames(tester);
    expect(repository.answers.single['values'], {
      'selected': ['line_8'],
    });
    await close(tester);
  });

  testWidgets('stop keeps what was written', (tester) async {
    await pumpChat(tester);
    await ask(tester, 'Tell me a long story');
    repository
      ..emit('start', {'message_id': 'a1'})
      ..emit('delta', {'text': 'Once upon a time'});
    await frames(tester);
    expect(find.byTooltip('Stop'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop'));
    await frames(tester);
    expect(find.text('Once upon a time'), findsOneWidget);
    expect(find.text('Stopped'), findsOneWidget);
    expect(find.byTooltip('Send'), findsOneWidget);
    await close(tester);
  });

  testWidgets('an error in the stream is said under its turn', (tester) async {
    await pumpChat(tester);
    await ask(tester, 'Hello');
    repository
      ..emit('start', {'message_id': 'a1'})
      ..emit('error', {'message': 'The model is unavailable.'});
    await repository.live!.close();
    await frames(tester);
    expect(find.text('The model is unavailable.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a rate limit shuts the composer and counts down', (
    tester,
  ) async {
    repository.refuse = NexoraAiException(
      statusCode: 429,
      message: 'You are sending messages too fast.',
      retryAfter: 30,
    );
    await pumpChat(tester);
    await ask(tester, 'Hello');

    expect(
      find.textContaining(
        'You are sending messages too fast. You can try again in',
      ),
      findsOneWidget,
    );
    expect(find.text('Waiting for the assistant to free up…'), findsOneWidget);
    expect(provider.canSend('Again'), isFalse);
    await close(tester);
  });

  testWidgets('a past conversation reopens from the history', (tester) async {
    repository.conversations.add(
      NexoraAiConversation(
        id: 'old',
        title: 'Leave balance',
        lastMessageAt: DateTime.now(),
        messageCount: 2,
      ),
    );
    repository.threads['old'] = NexoraAiThread.fromJson({
      'id': 'old',
      'title': 'Leave balance',
      'messages': [
        {'id': 'u1', 'role': 'user', 'content': 'My balance?'},
        {
          'id': 'a1',
          'role': 'assistant',
          'content': 'You have 12 days left.',
          'interactions': [
            {
              'id': 'old-card',
              'kind': 'confirm',
              'status': 'cancelled',
              'is_open': false,
              'payload': _card(id: 'old-card'),
            },
          ],
        },
      ],
    });
    await pumpChat(tester);

    await tester.tap(find.byTooltip('Conversations'));
    await frames(tester);
    expect(find.text('Your conversations'), findsOneWidget);
    expect(find.text('Today · 2 messages'), findsOneWidget);

    await tester.tap(find.text('Leave balance'));
    await frames(tester);
    expect(find.text('You have 12 days left.'), findsOneWidget);
    expect(find.text('Declined — nothing was changed.'), findsOneWidget);
    // The title shows under the name in the app bar.
    expect(find.text('Leave balance'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a conversation is renamed from the history', (tester) async {
    repository.conversations.add(
      NexoraAiConversation(
        id: 'old',
        title: 'Leave balance',
        lastMessageAt: DateTime.now(),
        messageCount: 2,
      ),
    );
    await pumpChat(tester);
    await tester.tap(find.byTooltip('Conversations'));
    await frames(tester);
    await tester.tap(find.byTooltip('More'));
    await frames(tester);
    await tester.tap(find.text('Rename'));
    await frames(tester);

    expect(find.text('Rename conversation'), findsOneWidget);
    // The hint and the count sit side by side, both whole.
    expect(find.text('Leave it empty to let Nexora name it.'), findsOneWidget);
    expect(find.text('13/160'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Annual leave');
    await tester.pump();
    expect(find.text('12/160'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'x' * 200);
    await tester.pump();
    expect(find.text('160/160'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Annual leave');
    await tester.tap(find.text('Save'));
    await frames(tester);
    expect(repository.renamed, [('old', 'Annual leave')]);
    expect(find.text('Annual leave'), findsOneWidget);
    await close(tester);
  });
}
