import 'dart:async';
import 'dart:convert';

import '../../models/nexoraAi/nexora_ai_models.dart';
import '../../utils/api_exception.dart';

/// A request to the AI service that was refused. [retryAfter] is how many
/// seconds to wait when the refusal was a rate limit (this person's send rate,
/// or the model provider's quota), from the body or the `Retry-After` header.
class NexoraAiException extends ApiException {
  final int? retryAfter;

  NexoraAiException({
    super.statusCode,
    super.message,
    super.details,
    this.retryAfter,
  });
}

/// One SSE frame as an event, or null if it carries no JSON object.
///
/// A frame is `event: name` and `data: {...}` lines; `data` is always one line
/// of JSON from this service, but several `data` lines are joined as SSE says.
NexoraAiStreamEvent? parseNexoraAiFrame(String frame) {
  var event = 'message';
  final data = <String>[];
  for (final line in const LineSplitter().convert(frame)) {
    if (line.startsWith('event:')) {
      event = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      data.add(line.substring(5).trim());
    }
  }
  if (data.isEmpty) return null;
  try {
    final decoded = jsonDecode(data.join('\n'));
    if (decoded is Map<String, dynamic>) {
      return NexoraAiStreamEvent(event, decoded);
    }
    if (decoded is Map) {
      return NexoraAiStreamEvent(event, decoded.cast<String, dynamic>());
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// The events in an SSE body.
///
/// Frames end with a blank line, and one can be split across network chunks
/// (and a character across two), so bytes are decoded as a stream and the
/// text after the last blank line waits for the next chunk.
Stream<NexoraAiStreamEvent> nexoraAiSseEvents(Stream<List<int>> bytes) async* {
  var buffer = '';
  await for (final chunk in bytes.cast<List<int>>().transform(utf8.decoder)) {
    buffer += chunk.replaceAll('\r\n', '\n');
    var end = buffer.indexOf('\n\n');
    while (end != -1) {
      final event = parseNexoraAiFrame(buffer.substring(0, end));
      buffer = buffer.substring(end + 2);
      if (event != null) yield event;
      end = buffer.indexOf('\n\n');
    }
  }
  final rest = parseNexoraAiFrame(buffer);
  if (rest != null) yield rest;
}

const Set<String> _unlabelled = {
  'non_field_errors',
  'detail',
  'error',
  'message',
  '__all__',
};

/// What a refused request said, as a sentence (web `readErrorMessage`).
///
/// The service answers `{error}`, DRF's `{detail}`, `{message}`, or a
/// serializer's `{field: [reasons]}`. A status code is never shown.
String nexoraAiErrorMessage(dynamic body, String fallback) {
  if (body is Map) {
    for (final key in const ['error', 'detail', 'message']) {
      final value = body[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
  }
  final parts = <String>[];
  void collect(dynamic value, String label) {
    if (value == null) return;
    if (value is List) {
      for (final inner in value) {
        collect(inner, label);
      }
      return;
    }
    if (value is Map) {
      value.forEach((key, inner) {
        final name = key.toString();
        collect(
          inner,
          _unlabelled.contains(name) ? '' : name.replaceAll('_', ' '),
        );
      });
      return;
    }
    final text = value.toString().trim();
    if (text.isNotEmpty) parts.add(label.isEmpty ? text : '$label: $text');
  }

  collect(body, '');
  if (parts.isEmpty) return fallback;
  final joined = parts.join('; ');
  return joined.length > 400 ? joined.substring(0, 400) : joined;
}

/// Seconds as something worth reading: `45s`, `3m 05s`, `2h 10m`.
String nexoraAiFormatWait(int seconds) {
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) {
    return '${seconds ~/ 60}m ${(seconds % 60).toString().padLeft(2, '0')}s';
  }
  return '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
}
