import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../models/nexoraAi/nexora_ai_models.dart';
import '../../repositories/nexoraAiRepositories/nexora_ai_repository.dart';
import '../../repositories/nexoraAiRepositories/nexora_ai_stream.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// A jump the assistant asked for after creating something (`navigate`).
typedef NexoraAiNavigation = ({String href, Duration delay});

/// A fresh random key per tap on a card (UUID v4 shape, under the server's
/// 128 characters), so a retried tap replays rather than acting twice.
String newNexoraAiIdempotencyKey([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [
    for (final b in bytes) b.toRadixString(16).padLeft(2, '0'),
  ].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// State of the Nexora AI chat.
///
/// Registered in `main.dart`, so it outlives the screen: closing the chat and
/// opening it again resumes the same thread (and a reply still streaming keeps
/// streaming). Sign-out rebuilds it, so each sign-in starts on a new chat, as
/// the web does.
class NexoraAiProvider extends SafeChangeNotifier {
  final NexoraAiRepository _repository;
  final DateTime Function() _clock;

  /// How long text deltas are gathered before the screen repaints. One repaint
  /// per token is wasted work; this is about two frames.
  final Duration deltaFlush;

  NexoraAiProvider({
    required NexoraAiRepository repository,
    DateTime Function()? clock,
    this.deltaFlush = const Duration(milliseconds: 40),
  }) : _repository = repository,
       _clock = clock ?? DateTime.now;

  static const int maxUploadBytes = 10 * 1024 * 1024;
  static const int maxFilesPerMessage = 5;

  // ── Conversation list ────────────────────────────────────────────────────

  DataUiStatus _conversationsStatus = DataUiStatus.initial;
  String? _conversationsError;
  List<NexoraAiConversation> _conversations = const [];
  bool _hasMoreConversations = false;
  bool _loadingMoreConversations = false;
  int _conversationsPage = 1;

  DataUiStatus get conversationsStatus => _conversationsStatus;
  String? get conversationsError => _conversationsError;
  List<NexoraAiConversation> get conversations => _conversations;
  bool get hasMoreConversations => _hasMoreConversations;
  bool get loadingMoreConversations => _loadingMoreConversations;

  // ── The open thread ──────────────────────────────────────────────────────

  String? _conversationId;
  List<NexoraAiMessage> _messages = [];
  bool _isLoadingThread = false;
  bool _isStreaming = false;
  String? _error;
  DateTime? _retryAt;
  List<NexoraAiPendingFile> _pendingFiles = const [];
  int _scrollSignal = 0;

  String? get conversationId => _conversationId;
  List<NexoraAiMessage> get messages => _messages;
  bool get isLoadingThread => _isLoadingThread;
  bool get isStreaming => _isStreaming;

  /// A failure with nowhere else to show: shown above the composer.
  String? get error => _error;

  /// When the assistant takes messages again, after a rate limit.
  DateTime? get retryAt => _retryAt;
  bool get isWaiting => _retryAt != null && _clock().isBefore(_retryAt!);
  List<NexoraAiPendingFile> get pendingFiles => _pendingFiles;
  bool get isUploading => _pendingFiles.any((f) => f.uploading);

  /// Bumped when the user acts (sends, answers a card): the transcript goes
  /// back to the newest message even if they had scrolled up.
  int get scrollSignal => _scrollSignal;

  NexoraAiConversation? get currentConversation {
    for (final c in _conversations) {
      if (c.id == _conversationId) return c;
    }
    return null;
  }

  /// The reply being written, between sending and its first word.
  bool get awaitingFirstToken =>
      _isStreaming &&
      !_messages.any((m) => m.isStreaming && m.content.isNotEmpty);

  final StreamController<NexoraAiNavigation> _navigations =
      StreamController<NexoraAiNavigation>.broadcast();

  /// Pages the assistant asked to open after creating something.
  Stream<NexoraAiNavigation> get navigations => _navigations.stream;

  CancelToken? _cancelToken;
  bool _stopped = false;
  Timer? _flushTimer;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (_disposed) return;
    _flushTimer?.cancel();
    _flushTimer = null;
    super.notifyListeners();
  }

  void _notifySoon() {
    if (_disposed || _flushTimer != null) return;
    _flushTimer = Timer(deltaFlush, notifyListeners);
  }

  @override
  void dispose() {
    _disposed = true;
    _flushTimer?.cancel();
    _cancelToken?.cancel();
    _navigations.close();
    super.dispose();
  }

  String _messageOf(Object error, String fallback) {
    if (error is ApiException) {
      final message = error.message;
      if (message != null && message.isNotEmpty) return message;
      return fallback;
    }
    return 'Network error. Please check your connection and try again.';
  }

  void _holdOff(int? seconds) {
    if (seconds == null || seconds <= 0) return;
    _retryAt = _clock().add(Duration(seconds: seconds));
  }

  // ── Conversations ────────────────────────────────────────────────────────

  /// Loads the conversation list the first time the chat opens.
  Future<void> ensureLoaded() async {
    if (_conversationsStatus != DataUiStatus.initial) return;
    await refreshConversations();
  }

  Future<void> refreshConversations({bool quiet = false}) async {
    if (!quiet) {
      _conversationsStatus = DataUiStatus.loading;
      _conversationsError = null;
      notifyListeners();
    }
    try {
      final page = await _repository.listConversations();
      _conversations = page.results;
      _hasMoreConversations = page.hasNext;
      _conversationsPage = 1;
      _conversationsStatus = _conversations.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      _conversationsError = null;
    } catch (e) {
      if (!quiet) {
        _conversationsStatus = DataUiStatus.error;
        _conversationsError = _messageOf(
          e,
          'Your conversations could not be loaded.',
        );
      }
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreConversations() async {
    if (!_hasMoreConversations || _loadingMoreConversations) return;
    _loadingMoreConversations = true;
    notifyListeners();
    try {
      final page = await _repository.listConversations(
        page: _conversationsPage + 1,
      );
      final known = {for (final c in _conversations) c.id};
      _conversations = [
        ..._conversations,
        for (final c in page.results)
          if (!known.contains(c.id)) c,
      ];
      _hasMoreConversations = page.hasNext;
      _conversationsPage += 1;
    } catch (e) {
      _conversationsError = _messageOf(
        e,
        'More conversations could not be loaded.',
      );
    } finally {
      _loadingMoreConversations = false;
      notifyListeners();
    }
  }

  Future<void> openThread(String id) async {
    if (_isStreaming || (id == _conversationId && _messages.isNotEmpty)) return;
    _isLoadingThread = true;
    _error = null;
    notifyListeners();
    try {
      final thread = await _repository.getConversation(id);
      _conversationId = thread.conversation.id;
      _messages = thread.messages;
      _pendingFiles = const [];
      _upsertConversation(thread.conversation);
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) {
        // Gone since the list was loaded: start fresh rather than complain.
        _conversations = _conversations.where((c) => c.id != id).toList();
        _conversationId = null;
        _messages = [];
      } else {
        _error = _messageOf(e, 'This conversation could not be opened.');
      }
    } finally {
      _isLoadingThread = false;
      notifyListeners();
    }
  }

  void _upsertConversation(NexoraAiConversation conversation) {
    final index = _conversations.indexWhere((c) => c.id == conversation.id);
    if (index == -1) {
      _conversations = [conversation, ..._conversations];
    } else {
      _conversations = [..._conversations]..[index] = conversation;
    }
    if (_conversationsStatus == DataUiStatus.empty) {
      _conversationsStatus = DataUiStatus.loaded;
    }
  }

  /// A new, empty chat. Nothing is created on the server until the first
  /// message or file, so an unused "new chat" leaves no empty thread behind.
  void startNewConversation() {
    if (_isStreaming) return;
    _conversationId = null;
    _messages = [];
    _pendingFiles = const [];
    _error = null;
    notifyListeners();
  }

  Future<String?> _ensureConversation() async {
    final existing = _conversationId;
    if (existing != null) return existing;
    try {
      final conversation = await _repository.createConversation();
      _conversationId = conversation.id;
      _upsertConversation(conversation);
      return conversation.id;
    } catch (e) {
      _error = _messageOf(e, 'A new conversation could not be started.');
      notifyListeners();
      return null;
    }
  }

  /// Removes a thread from the list (the server archives it).
  Future<bool> archive(String id) async {
    final before = _conversations;
    _conversations = _conversations.where((c) => c.id != id).toList();
    if (_conversations.isEmpty) _conversationsStatus = DataUiStatus.empty;
    final wasOpen = id == _conversationId && !_isStreaming;
    if (wasOpen) {
      _conversationId = null;
      _messages = [];
    }
    notifyListeners();
    try {
      await _repository.archiveConversation(id);
      return true;
    } catch (e) {
      _conversations = before;
      if (before.isNotEmpty) _conversationsStatus = DataUiStatus.loaded;
      _conversationsError = _messageOf(
        e,
        'The conversation could not be removed.',
      );
      notifyListeners();
      return false;
    }
  }

  /// Renames a thread at once and puts the old name back if refused. An empty
  /// [title] lets the service name it again.
  Future<bool> rename(String id, String title) async {
    final index = _conversations.indexWhere((c) => c.id == id);
    if (index == -1) return false;
    final previous = _conversations[index];
    final next = title.trim();
    if (next == previous.title) return true;
    _conversations = [..._conversations]
      ..[index] = previous.copyWith(title: next, titleSource: 'user');
    notifyListeners();
    try {
      final updated = await _repository.renameConversation(id, next);
      _upsertConversation(updated);
      notifyListeners();
      return true;
    } catch (e) {
      final at = _conversations.indexWhere((c) => c.id == id);
      if (at != -1) _conversations = [..._conversations]..[at] = previous;
      _conversationsError = _messageOf(
        e,
        'The conversation could not be renamed.',
      );
      notifyListeners();
      return false;
    }
  }

  // ── Files ────────────────────────────────────────────────────────────────

  /// Uploads a file for the next message. False (with [error] set) when it
  /// was refused here or by the server.
  Future<bool> attachFile({
    required String name,
    required Uint8List bytes,
  }) async {
    if (bytes.length > maxUploadBytes) {
      _error = 'Files must be under ${maxUploadBytes ~/ (1024 * 1024)} MB.';
      notifyListeners();
      return false;
    }
    if (_pendingFiles.length >= maxFilesPerMessage) {
      _error = 'Up to $maxFilesPerMessage files per message.';
      notifyListeners();
      return false;
    }
    final placeholder = NexoraAiPendingFile(
      localId: '$name-${_clock().microsecondsSinceEpoch}',
      name: name,
      sizeBytes: bytes.length,
    );
    _pendingFiles = [..._pendingFiles, placeholder];
    _error = null;
    notifyListeners();

    final conversationId = await _ensureConversation();
    if (conversationId == null) {
      _dropPending(placeholder.localId);
      return false;
    }
    try {
      final uploaded = await _repository.uploadAttachment(
        conversationId: conversationId,
        fileName: name,
        bytes: bytes,
      );
      if (!_pendingFiles.any((f) => f.localId == placeholder.localId)) {
        return false; // removed while uploading
      }
      _pendingFiles = [
        for (final f in _pendingFiles)
          if (f.localId == placeholder.localId)
            NexoraAiPendingFile(
              localId: f.localId,
              name: uploaded.originalName,
              sizeBytes: uploaded.sizeBytes,
              attachment: uploaded,
            )
          else
            f,
      ];
      notifyListeners();
      return true;
    } catch (e) {
      _error = _messageOf(e, 'Upload failed.');
      _dropPending(placeholder.localId);
      return false;
    }
  }

  void _dropPending(String localId) {
    _pendingFiles = _pendingFiles.where((f) => f.localId != localId).toList();
    notifyListeners();
  }

  void removePendingFile(String localId) => _dropPending(localId);

  Future<void> openAttachment(NexoraAiAttachment file) =>
      _repository.openAttachment(file);

  // ── Talking ──────────────────────────────────────────────────────────────

  bool canSend(String text) =>
      !_isStreaming &&
      !isWaiting &&
      !isUploading &&
      (text.trim().isNotEmpty || _pendingFiles.isNotEmpty);

  /// Sends a message and streams the reply into [messages]. False when it was
  /// not sent at all (nothing to send, busy, or no conversation could be
  /// started), so the screen can give the text back.
  Future<bool> send(String text) async {
    final content = text.trim();
    if (!canSend(content)) return false;

    // The bubble appears at once; its id is provisional until `user_message`.
    final files = [
      for (final f in _pendingFiles)
        if (f.attachment != null) f.attachment!,
    ];
    final provisional = 'local-${_clock().microsecondsSinceEpoch}';
    final bubble = NexoraAiMessage(
      id: provisional,
      role: 'user',
      content: content,
      attachments: files,
      createdAt: _clock(),
      live: true,
    );
    final pending = _pendingFiles;
    _messages = [..._messages, bubble];
    _pendingFiles = const [];
    _error = null;
    _retryAt = null;
    _scrollSignal++;
    _isStreaming = true;
    notifyListeners();

    final conversationId = await _ensureConversation();
    if (conversationId == null) {
      _messages = _messages.where((m) => !identical(m, bubble)).toList();
      _pendingFiles = pending;
      _isStreaming = false;
      notifyListeners();
      return false;
    }

    await _runStream(
      (token) => _repository.streamMessage(
        conversationId: conversationId,
        content: content,
        attachmentIds: [for (final f in files) f.id],
        cancelToken: token,
      ),
      provisionalId: provisional,
    );
    return true;
  }

  /// Answers a card. It is closed before the request goes out, so a second
  /// tap cannot act twice; if the request never lands it opens again.
  Future<void> respondTo(
    String interactionId,
    String optionId, [
    Map<String, dynamic> values = const {},
  ]) async {
    final conversationId = _conversationId;
    if (conversationId == null || _isStreaming) return;
    final card = _findCard(interactionId);
    if (card == null || !card.isOpen) return;

    card
      ..isOpen = false
      ..status = 'sending';
    _error = null;
    _scrollSignal++;

    final ok = await _runStream(
      (token) => _repository.respondToInteraction(
        conversationId: conversationId,
        interactionId: interactionId,
        optionId: optionId,
        values: values,
        idempotencyKey: newNexoraAiIdempotencyKey(),
        cancelToken: token,
      ),
    );
    if (!ok && card.isSending) {
      card
        ..isOpen = true
        ..status = 'pending';
      notifyListeners();
    }
  }

  NexoraAiInteraction? _findCard(String id) {
    for (final message in _messages) {
      for (final card in message.interactions) {
        if (card.id == id) return card;
      }
    }
    return null;
  }

  /// Stops the reply being written. What was written is kept.
  void stop() {
    if (!_isStreaming) return;
    _stopped = true;
    _cancelToken?.cancel('stopped');
  }

  /// Runs one streamed request. False when it failed before reaching the
  /// assistant (so a card can be offered again).
  Future<bool> _runStream(
    Stream<NexoraAiStreamEvent> Function(CancelToken token) open, {
    String? provisionalId,
  }) async {
    final token = CancelToken();
    _cancelToken = token;
    _stopped = false;
    _isStreaming = true;
    notifyListeners();

    NexoraAiMessage? assistant;
    var reached = false;
    try {
      await for (final event in open(token)) {
        reached = true;
        assistant = _apply(event, assistant, provisionalId);
      }
      if (_stopped) {
        _cancel(assistant);
      } else if (assistant != null && assistant.isStreaming) {
        assistant
          ..status = NexoraAiMessageStatus.failed
          ..error = 'The connection was lost before the answer finished.';
      }
    } catch (e) {
      if (_stopped || (e is DioException && CancelToken.isCancel(e))) {
        _cancel(assistant);
        reached = true;
      } else {
        _error = _messageOf(
          e,
          'The assistant could not be reached. Please try again.',
        );
        if (e is NexoraAiException) _holdOff(e.retryAfter);
        if (assistant != null && assistant.isStreaming) {
          assistant
            ..status = NexoraAiMessageStatus.failed
            ..error = _error;
          // Said once, under the turn, unless there is a wait to count down.
          if (!isWaiting) _error = null;
        }
      }
    } finally {
      if (identical(_cancelToken, token)) _cancelToken = null;
      _isStreaming = false;
      notifyListeners();
    }
    // A new thread is named from its first question, a moment later.
    unawaited(refreshConversations(quiet: true));
    return reached;
  }

  void _cancel(NexoraAiMessage? assistant) {
    if (assistant != null && assistant.isStreaming) {
      assistant.status = NexoraAiMessageStatus.cancelled;
    }
  }

  /// Applies one SSE frame (guide §2). Returns the assistant message being
  /// written, which `start` creates.
  NexoraAiMessage? _apply(
    NexoraAiStreamEvent event,
    NexoraAiMessage? assistant,
    String? provisionalId,
  ) {
    final data = event.data;
    switch (event.event) {
      case 'user_message':
        final id = data['message_id']?.toString();
        if (id != null && provisionalId != null) {
          for (final m in _messages) {
            if (m.id == provisionalId) m.id = id;
          }
        }
        return assistant;

      case 'start':
        final message = NexoraAiMessage(
          id:
              data['message_id']?.toString() ??
              'assistant-${_clock().microsecondsSinceEpoch}',
          role: 'assistant',
          status: NexoraAiMessageStatus.streaming,
          createdAt: _clock(),
          live: true,
        );
        _messages = [..._messages, message];
        notifyListeners();
        return message;

      case 'delta':
        if (assistant != null) {
          assistant.content += data['text']?.toString() ?? '';
          _notifySoon();
        }
        return assistant;

      case 'findings':
        assistant?.blocks.findings = NexoraAiFinding.listFrom(data['items']);
      case 'facts':
        assistant?.blocks.facts = NexoraAiFact.listFrom(data['items']);
      case 'references':
        assistant?.blocks.references = NexoraAiReference.listFrom(
          data['items'],
        );
      case 'assumed':
        assistant?.blocks.assumed = [
          for (final f
              in (data['fields'] is List ? data['fields'] as List : const []))
            f.toString(),
        ];
      case 'boq_ingest':
        assistant?.blocks.boqIngest = data;

      case 'interaction':
        if (assistant != null) {
          final card = NexoraAiInteraction.fromLivePayload(data);
          assistant.interactions = [
            for (final c in assistant.interactions)
              if (c.id != card.id) c,
            card,
          ];
        }

      case 'interaction_resolved':
        final card = _findCard(data['interaction_id']?.toString() ?? '');
        if (card != null) {
          card
            ..status = data['status']?.toString() ?? 'answered'
            ..outcome = data['outcome']?.toString() ?? card.outcome
            ..isOpen = false;
        }

      case 'done':
        if (assistant != null) {
          assistant.status = NexoraAiMessageStatus.complete;
        }

      case 'navigate':
        final href = data['href']?.toString() ?? '';
        if (href.startsWith('/') && !href.startsWith('//')) {
          final delay = data['delay_ms'];
          _navigations.add((
            href: href,
            delay: Duration(
              milliseconds: delay is num ? max(0, delay.toInt()) : 0,
            ),
          ));
        }
        return assistant;

      case 'error':
        final message = data['message']?.toString().trim();
        final text = message == null || message.isEmpty
            ? 'This answer could not be completed.'
            : message;
        final retryAfter = data['retry_after'];
        _holdOff(
          retryAfter is num ? retryAfter.ceil() : int.tryParse('$retryAfter'),
        );
        // Pinned under the turn it belongs to; a wait also shows above the
        // composer, beside the countdown.
        if (assistant == null || retryAfter != null) _error = text;
        if (assistant != null) {
          assistant
            ..status = NexoraAiMessageStatus.failed
            ..error = text;
        }

      default:
        return assistant;
    }
    notifyListeners();
    return assistant;
  }

  void clearError() {
    _error = null;
    _conversationsError = null;
    if (!isWaiting) _retryAt = null;
    notifyListeners();
  }
}
