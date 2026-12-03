// Nexora AI chat (TCL-AGENTIC-AI `conversations/serializers.py`, the mobile
// guide `Nexora_AI_Guide.txt`, web `NexoraAIContext.jsx`).
//
// A message is built two ways: from the SSE frames of a live reply, and from
// `GET conversations/{id}/` when a thread is reopened. Both produce the same
// shape, so one renderer handles both. Messages and cards are mutable because
// a live reply changes them frame by frame; the provider owns them and
// notifies after each change.

String _asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

bool _asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value == 'true') return true;
  if (value == 'false') return false;
  return fallback;
}

DateTime? _asDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

List<Map<String, dynamic>> _maps(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map<String, dynamic>)
        item
      else if (item is Map)
        item.cast<String, dynamic>(),
  ];
}

List<String> _strings(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item != null && item.toString().trim().isNotEmpty) item.toString(),
  ];
}

Map<String, dynamic>? _map(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return null;
}

/// One row of the conversation list.
class NexoraAiConversation {
  final String id;
  final String title;

  /// `auto` while the service names the thread, `user` once renamed.
  final String titleSource;
  final DateTime? createdAt;
  final DateTime? lastMessageAt;
  final int messageCount;

  const NexoraAiConversation({
    required this.id,
    this.title = '',
    this.titleSource = '',
    this.createdAt,
    this.lastMessageAt,
    this.messageCount = 0,
  });

  factory NexoraAiConversation.fromJson(Map<String, dynamic> json) =>
      NexoraAiConversation(
        id: _asString(json['id']),
        title: _asString(json['title']).trim(),
        titleSource: _asString(json['title_source']),
        createdAt: _asDate(json['created_at']),
        lastMessageAt: _asDate(json['last_message_at']),
        messageCount: _asInt(json['message_count']),
      );

  NexoraAiConversation copyWith({String? title, String? titleSource}) =>
      NexoraAiConversation(
        id: id,
        title: title ?? this.title,
        titleSource: titleSource ?? this.titleSource,
        createdAt: createdAt,
        lastMessageAt: lastMessageAt,
        messageCount: messageCount,
      );

  /// What the list shows; a thread is named after its first question.
  String get displayTitle => title.isEmpty ? 'Untitled conversation' : title;
}

/// A page of [NexoraAiConversation]s (DRF page-number pagination, 20 a page).
class NexoraAiConversationPage {
  final List<NexoraAiConversation> results;
  final bool hasNext;

  const NexoraAiConversationPage({required this.results, this.hasNext = false});

  factory NexoraAiConversationPage.fromJson(dynamic json) {
    if (json is List) {
      return NexoraAiConversationPage(
        results: _maps(json).map(NexoraAiConversation.fromJson).toList(),
      );
    }
    final map = _map(json) ?? const {};
    return NexoraAiConversationPage(
      results: _maps(
        map['results'],
      ).map(NexoraAiConversation.fromJson).toList(),
      hasNext: map['next'] != null,
    );
  }
}

/// A file attached to a message.
class NexoraAiAttachment {
  final String id;
  final String originalName;
  final String contentType;
  final int sizeBytes;

  /// The service reads the text out of each upload in the background.
  final String extractionStatus;

  const NexoraAiAttachment({
    required this.id,
    this.originalName = '',
    this.contentType = '',
    this.sizeBytes = 0,
    this.extractionStatus = '',
  });

  factory NexoraAiAttachment.fromJson(Map<String, dynamic> json) =>
      NexoraAiAttachment(
        id: _asString(json['id']),
        originalName: _asString(json['original_name'], 'File'),
        contentType: _asString(json['content_type']),
        sizeBytes: _asInt(json['size_bytes']),
        extractionStatus: _asString(json['extraction_status']),
      );
}

/// A label and its value: a chip under a reply, or a line on a card.
class NexoraAiFact {
  final String label;
  final String value;

  /// Bold on a card (the figure the card is about).
  final bool emphasis;

  const NexoraAiFact({
    required this.label,
    required this.value,
    this.emphasis = false,
  });

  factory NexoraAiFact.fromJson(Map<String, dynamic> json) => NexoraAiFact(
    label: _asString(json['label']),
    value: _asString(json['value']),
    emphasis: _asBool(json['emphasis']),
  );

  static List<NexoraAiFact> listFrom(dynamic value) =>
      _maps(value).map(NexoraAiFact.fromJson).toList();
}

/// A link into the app. The server builds [href] from a record id; the model
/// never writes one. It is a path of the **web** app (`/leave-management/…`).
class NexoraAiReference {
  final String label;
  final String href;

  const NexoraAiReference({required this.label, required this.href});

  factory NexoraAiReference.fromJson(Map<String, dynamic> json) =>
      NexoraAiReference(
        label: _asString(json['label']),
        href: _asString(json['href']),
      );

  /// Only relative paths are followed (guide §5).
  static List<NexoraAiReference> listFrom(dynamic value) => _maps(value)
      .map(NexoraAiReference.fromJson)
      .where((r) => r.href.startsWith('/') && !r.href.startsWith('//'))
      .toList();
}

/// A tool's result laid out as a table (`agent/tools/results.py` `layout`).
/// Every cell is a string already formatted on the server.
class NexoraAiFindingDisplay {
  final String title;
  final List<NexoraAiFact> facts;
  final List<String> columns;

  /// `right` marks a column of figures.
  final List<String> align;
  final List<List<String>> rows;
  final List<String> notes;

  const NexoraAiFindingDisplay({
    this.title = '',
    this.facts = const [],
    this.columns = const [],
    this.align = const [],
    this.rows = const [],
    this.notes = const [],
  });

  factory NexoraAiFindingDisplay.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    return NexoraAiFindingDisplay(
      title: _asString(json['title']),
      facts: NexoraAiFact.listFrom(json['facts']),
      columns: [
        for (final c
            in (json['columns'] is List ? json['columns'] as List : const []))
          _asString(c),
      ],
      align: [
        for (final a
            in (json['align'] is List ? json['align'] as List : const []))
          _asString(a),
      ],
      rows: [
        if (rawRows is List)
          for (final row in rawRows)
            if (row is List) [for (final cell in row) _asString(cell)],
      ],
      notes: _strings(json['notes']),
    );
  }

  bool isRightAligned(int column) =>
      column < align.length && align[column] == 'right';
}

/// What a tool found, shown under the reply's text.
class NexoraAiFinding {
  final String tool;

  /// False when the reply's sentence already says all of it: not drawn.
  final bool show;
  final String text;
  final NexoraAiFindingDisplay? display;

  const NexoraAiFinding({
    this.tool = '',
    this.show = true,
    this.text = '',
    this.display,
  });

  factory NexoraAiFinding.fromJson(Map<String, dynamic> json) {
    final display = _map(json['display']);
    return NexoraAiFinding(
      tool: _asString(json['tool']),
      show: _asBool(json['show'], true),
      text: _asString(json['text']),
      display: display == null
          ? null
          : NexoraAiFindingDisplay.fromJson(display),
    );
  }

  static List<NexoraAiFinding> listFrom(dynamic value) =>
      _maps(value).map(NexoraAiFinding.fromJson).toList();

  /// A table when there are rows to draw; a text box otherwise.
  bool get isTable => display?.rows.isNotEmpty ?? false;
}

/// The findings worth drawing (web `visibleFindings`): tables, and text that
/// is not already in the reply. A hidden one, or one with nothing in it, is
/// dropped.
List<NexoraAiFinding> nexoraAiVisibleFindings(List<NexoraAiFinding> items) => [
  for (final finding in items)
    if (finding.show && (finding.isTable || finding.text.trim().isNotEmpty))
      finding,
];

/// The structured parts of an assistant turn, besides its text.
class NexoraAiBlocks {
  List<NexoraAiFinding> findings;
  List<NexoraAiFact> facts;
  List<NexoraAiReference> references;

  /// Fields the assistant assumed rather than asked about.
  List<String> assumed;

  /// A BOQ document being read (ERP project management). Shown as a note:
  /// reviewing and importing it is done on the web.
  Map<String, dynamic>? boqIngest;

  NexoraAiBlocks({
    this.findings = const [],
    this.facts = const [],
    this.references = const [],
    this.assumed = const [],
    this.boqIngest,
  });

  factory NexoraAiBlocks.fromJson(dynamic json) {
    final map = _map(json);
    if (map == null) return NexoraAiBlocks();
    return NexoraAiBlocks(
      findings: NexoraAiFinding.listFrom(map['findings']),
      facts: NexoraAiFact.listFrom(map['facts']),
      references: NexoraAiReference.listFrom(map['references']),
      assumed: _strings(map['assumed']),
      boqIngest: _map(map['boq_ingest']),
    );
  }
}

/// An option on a card: a button, or (role `pick`) a checkbox row.
class NexoraAiCardOption {
  final String id;
  final String label;

  /// `primary`, `danger` or `neutral`.
  final String variant;

  /// `action` (a button) or `pick` (a row to tick on a multi-choice card).
  final String role;

  const NexoraAiCardOption({
    required this.id,
    required this.label,
    this.variant = 'neutral',
    this.role = 'action',
  });

  factory NexoraAiCardOption.fromJson(Map<String, dynamic> json) =>
      NexoraAiCardOption(
        id: _asString(json['id']),
        label: _asString(json['label']),
        variant: _asString(json['variant'], 'neutral'),
        role: _asString(json['role'], 'action'),
      );

  static const String declineId = 'decline';

  bool get isDecline => id == declineId;
  bool get isPick => role == 'pick';
}

/// A choice in a `select` field. Its [id] is what is sent, often a UUID.
class NexoraAiFieldOption {
  final String id;
  final String label;

  const NexoraAiFieldOption({required this.id, required this.label});

  factory NexoraAiFieldOption.fromJson(Map<String, dynamic> json) =>
      NexoraAiFieldOption(
        id: _asString(json['id']),
        label: _asString(json['label']),
      );
}

/// A field on a card.
class NexoraAiCardField {
  final String name;
  final String label;

  /// `text`, `textarea`, `number` (a whole number), `date` (YYYY-MM-DD) or
  /// `select`.
  final String type;
  final bool required;
  final String placeholder;
  final String value;
  final List<NexoraAiFieldOption> options;

  const NexoraAiCardField({
    required this.name,
    required this.label,
    this.type = 'text',
    this.required = false,
    this.placeholder = '',
    this.value = '',
    this.options = const [],
  });

  factory NexoraAiCardField.fromJson(Map<String, dynamic> json) =>
      NexoraAiCardField(
        name: _asString(json['name']),
        label: _asString(json['label']),
        type: _asString(json['type'], 'text'),
        required: _asBool(json['required']),
        placeholder: _asString(json['placeholder']),
        value: _asString(json['value']),
        options: _maps(
          json['options'],
        ).map(NexoraAiFieldOption.fromJson).toList(),
      );
}

/// What a card shows. Everything on it was computed by the server.
class NexoraAiCardPayload {
  /// `confirm`, `input`, `choice`, `multi_choice` or `form`.
  final String kind;
  final String title;
  final String summary;
  final List<NexoraAiFact> facts;
  final List<String> warnings;
  final List<NexoraAiCardField> fields;
  final List<NexoraAiCardOption> options;
  final List<NexoraAiReference> references;

  const NexoraAiCardPayload({
    this.kind = 'confirm',
    this.title = '',
    this.summary = '',
    this.facts = const [],
    this.warnings = const [],
    this.fields = const [],
    this.options = const [],
    this.references = const [],
  });

  factory NexoraAiCardPayload.fromJson(dynamic json, {String? kind}) {
    final map = _map(json) ?? const {};
    return NexoraAiCardPayload(
      kind: _asNullableString(map['kind']) ?? kind ?? 'confirm',
      title: _asString(map['title']),
      summary: _asString(map['summary']),
      facts: NexoraAiFact.listFrom(map['facts']),
      warnings: _strings(map['warnings']),
      fields: _maps(map['fields']).map(NexoraAiCardField.fromJson).toList(),
      options: _maps(map['options']).map(NexoraAiCardOption.fromJson).toList(),
      references: NexoraAiReference.listFrom(map['references']),
    );
  }

  bool get isMultiChoice => kind == 'multi_choice';
  bool get isChoice => kind == 'choice';

  /// Checkbox rows of a multi-choice card.
  List<NexoraAiCardOption> get picks => [
    for (final o in options)
      if (o.isPick) o,
  ];

  /// Buttons, decline excluded.
  List<NexoraAiCardOption> get actions => [
    for (final o in options)
      if (!o.isPick && !o.isDecline) o,
  ];

  NexoraAiCardOption? get decline {
    for (final o in options) {
      if (o.isDecline) return o;
    }
    return null;
  }
}

/// A card the assistant raised: a question with buttons. Answering it is the
/// only way the assistant changes a record anywhere.
class NexoraAiInteraction {
  final String id;
  final String kind;
  final NexoraAiCardPayload payload;

  /// `pending`, `sending` (answered here, reply not back), `answered`,
  /// `cancelled`, `expired` or `superseded`.
  String status;

  /// Whether the action went through: `done`, `answered` or `failed`. A write
  /// HRM refused also ends `answered` in [status], so only this tells.
  String? outcome;
  bool isOpen;

  NexoraAiInteraction({
    required this.id,
    required this.kind,
    required this.payload,
    this.status = 'pending',
    this.outcome,
    this.isOpen = true,
  });

  factory NexoraAiInteraction.fromJson(Map<String, dynamic> json) {
    final kind = _asString(json['kind'], 'confirm');
    return NexoraAiInteraction(
      id: _asString(json['id']),
      kind: kind,
      payload: NexoraAiCardPayload.fromJson(json['payload'], kind: kind),
      status: _asString(json['status'], 'pending'),
      outcome: _asNullableString(json['outcome']),
      isOpen: _asBool(json['is_open']),
    );
  }

  /// A card as the SSE `interaction` frame brings it: the frame is the payload.
  factory NexoraAiInteraction.fromLivePayload(Map<String, dynamic> data) {
    final kind = _asString(data['kind'], 'confirm');
    return NexoraAiInteraction(
      id: _asString(data['id']),
      kind: kind,
      payload: NexoraAiCardPayload.fromJson(data, kind: kind),
    );
  }

  bool get isSending => status == 'sending';

  /// Closed and not waiting for its reply.
  bool get isSettled => !isOpen && !isSending;
  bool get failed => outcome == 'failed';
}

/// What a closed card says (guide §4). [NexoraAiInteraction.outcome] first:
/// it is the only thing that tells a write that went through from one that
/// did not.
String nexoraAiSettledLabel(NexoraAiInteraction card) {
  switch (card.outcome) {
    case 'failed':
      return 'This did not go through — nothing was changed.';
    case 'answered':
      return 'Answered.';
    case 'done':
      return 'Confirmed.';
  }
  return switch (card.status) {
    'sending' => 'Working…',
    'cancelled' => 'Declined — nothing was changed.',
    'expired' => 'This expired before it was confirmed.',
    'superseded' => 'Replaced by a newer request.',
    _ => 'Confirmed.',
  };
}

abstract final class NexoraAiMessageStatus {
  static const streaming = 'streaming';
  static const complete = 'complete';
  static const failed = 'failed';
  static const cancelled = 'cancelled';
}

/// One turn of a conversation.
class NexoraAiMessage {
  /// Stable for the widget tree: a user message's [id] is provisional until
  /// the server names it, and this does not change with it.
  final String key;
  String id;

  /// `user` or `assistant`.
  final String role;

  /// Plain text. Never rendered as Markdown or HTML: it is model output.
  String content;
  String status;
  String? error;
  final List<NexoraAiAttachment> attachments;
  NexoraAiBlocks blocks;
  List<NexoraAiInteraction> interactions;
  final DateTime? createdAt;

  /// Arrived while the screen was open, so it animates in.
  final bool live;

  NexoraAiMessage({
    required this.id,
    required this.role,
    String? key,
    this.content = '',
    this.status = NexoraAiMessageStatus.complete,
    this.error,
    this.attachments = const [],
    NexoraAiBlocks? blocks,
    List<NexoraAiInteraction>? interactions,
    this.createdAt,
    this.live = false,
  }) : key = key ?? id,
       blocks = blocks ?? NexoraAiBlocks(),
       interactions = interactions ?? [];

  factory NexoraAiMessage.fromJson(Map<String, dynamic> json) =>
      NexoraAiMessage(
        id: _asString(json['id']),
        role: _asString(json['role'], 'assistant'),
        content: _asString(json['content']),
        status: _asString(json['status'], NexoraAiMessageStatus.complete),
        error: _asNullableString(json['error']),
        attachments: _maps(
          json['attachments'],
        ).map(NexoraAiAttachment.fromJson).toList(),
        blocks: NexoraAiBlocks.fromJson(json['blocks']),
        interactions: _maps(
          json['interactions'],
        ).map(NexoraAiInteraction.fromJson).toList(),
        createdAt: _asDate(json['created_at']),
      );

  bool get isUser => role == 'user';
  bool get isStreaming => status == NexoraAiMessageStatus.streaming;
  bool get isFailed => status == NexoraAiMessageStatus.failed;
  bool get isCancelled => status == NexoraAiMessageStatus.cancelled;
}

/// One thread with its messages.
class NexoraAiThread {
  final NexoraAiConversation conversation;
  final List<NexoraAiMessage> messages;

  const NexoraAiThread({required this.conversation, required this.messages});

  factory NexoraAiThread.fromJson(Map<String, dynamic> json) => NexoraAiThread(
    conversation: NexoraAiConversation.fromJson(json),
    messages: _maps(json['messages']).map(NexoraAiMessage.fromJson).toList(),
  );
}

/// A file being attached to the next message.
class NexoraAiPendingFile {
  final String localId;
  final String name;
  final int sizeBytes;

  /// Set once the upload has finished.
  final NexoraAiAttachment? attachment;

  const NexoraAiPendingFile({
    required this.localId,
    required this.name,
    this.sizeBytes = 0,
    this.attachment,
  });

  bool get uploading => attachment == null;
}

/// One Server-Sent Events frame.
class NexoraAiStreamEvent {
  final String event;
  final Map<String, dynamic> data;

  const NexoraAiStreamEvent(this.event, this.data);

  @override
  String toString() => 'NexoraAiStreamEvent($event, $data)';
}
