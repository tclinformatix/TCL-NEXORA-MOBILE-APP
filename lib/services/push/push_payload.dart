import 'dart:convert';

/// A push notification as the HRM server sends it: the text to show and a
/// small `data` map (`notification_id`, `user_notification_id`,
/// `notification_type`, `link`).
///
/// The same shape travels inside a local notification the app shows itself
/// (when it is in front), so a tap means the same thing wherever it came from.
class PushPayload {
  final String? notificationId;

  /// The user's own record of the message (what marking it read takes).
  final int? userNotificationId;
  final String type;

  /// The web address the message points at, if any.
  final String? link;
  final String title;
  final String body;

  const PushPayload({
    this.notificationId,
    this.userNotificationId,
    this.type = 'info',
    this.link,
    this.title = '',
    this.body = '',
  });

  factory PushPayload.fromData(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    String? text(String key) {
      final value = data[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    return PushPayload(
      notificationId: text('notification_id'),
      userNotificationId: int.tryParse(text('user_notification_id') ?? ''),
      type: text('notification_type') ?? 'info',
      link: text('link'),
      title: title ?? text('title') ?? '',
      body: body ?? text('body') ?? '',
    );
  }

  /// A stable id for the system notification, so the same message shown twice
  /// replaces itself instead of piling up.
  int get localId {
    final key =
        userNotificationId ?? notificationId?.hashCode ?? title.hashCode;
    return key & 0x7fffffff;
  }

  /// The text a local notification carries.
  String encode() => jsonEncode({
    'push': true,
    'notification_id': notificationId,
    'user_notification_id': userNotificationId?.toString(),
    'notification_type': type,
    'link': link,
    'title': title,
    'body': body,
  });

  /// The payload [encode] wrote, or null for any other text (a file download's,
  /// say).
  static PushPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['push'] != true) return null;
      return PushPayload.fromData(decoded.cast<String, dynamic>());
    } on FormatException {
      return null;
    }
  }
}
