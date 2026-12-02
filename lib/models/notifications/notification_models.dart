/// How the server tells what a notification is about. Unknown types read as
/// [info], so a type added on the server never breaks the list.
enum NotificationKind {
  info,
  success,
  warning,
  error,
  announcement,
  reminder,
  alert,
  system;

  static NotificationKind parse(String? value) {
    for (final kind in values) {
      if (kind.name == value) return kind;
    }
    return info;
  }
}

/// One notification as the signed-in user has it: the message and whether they
/// have read it. [id] is the user's own record (what marking as read takes);
/// [notificationId] is the message, shared by everyone it was sent to.
class AppNotification {
  final int id;
  final String notificationId;
  final NotificationKind kind;
  final String title;
  final String description;

  /// The web address the message points at, if any (see `AppLinks`).
  final String? link;
  final String? companyName;
  final bool read;
  final DateTime? createdAt;

  /// The server's own wording ("2 hours, 5 minutes"), for a message whose time
  /// could not be read.
  final String timeAgo;

  const AppNotification({
    required this.id,
    required this.notificationId,
    required this.kind,
    required this.title,
    required this.description,
    this.link,
    this.companyName,
    required this.read,
    this.createdAt,
    this.timeAgo = '',
  });

  bool get hasLink => link != null && link!.isNotEmpty;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    notificationId: notificationId,
    kind: kind,
    title: title,
    description: description,
    link: link,
    companyName: companyName,
    read: read ?? this.read,
    createdAt: createdAt,
    timeAgo: timeAgo,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final message = json['notification'] is Map
        ? (json['notification'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final link = message['link'];
    final company = message['company_name'];
    return AppNotification(
      id: (json['id'] as num?)?.toInt() ?? 0,
      notificationId: '${message['id'] ?? ''}',
      kind: NotificationKind.parse(message['notification_type'] as String?),
      title: '${message['title'] ?? ''}',
      description: '${message['description'] ?? ''}',
      link: link is String && link.isNotEmpty ? link : null,
      companyName: company is String && company.isNotEmpty ? company : null,
      read: json['read'] == true,
      // The message's own timestamp is a full ISO time; the record's is only a
      // day, so it is the one to sort and group by.
      createdAt: DateTime.tryParse('${message['created_at'] ?? ''}')?.toLocal(),
      timeAgo: '${json['time_ago'] ?? ''}',
    );
  }
}

/// The days the notifications list is narrowed to: from [start] to [end], both
/// included, either one optional. Dates only; the time of day is dropped.
class NotificationRange {
  final DateTime? start;
  final DateTime? end;

  NotificationRange({DateTime? start, DateTime? end})
    : start = start == null ? null : _day(start),
      end = end == null ? null : _day(end);

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  bool get isEmpty => start == null && end == null;

  /// How many of the two ends are set (the filter badge).
  int get count => (start == null ? 0 : 1) + (end == null ? 0 : 1);

  NotificationRange copyWith({
    DateTime? start,
    DateTime? end,
    bool clearStart = false,
    bool clearEnd = false,
  }) => NotificationRange(
    start: clearStart ? null : start ?? this.start,
    end: clearEnd ? null : end ?? this.end,
  );

  /// Whether a notification sent at [when] falls inside. One with no known time
  /// is kept out, since it cannot be shown to belong.
  bool contains(DateTime? when) {
    if (isEmpty) return true;
    if (when == null) return false;
    final day = _day(when.toLocal());
    if (start != null && day.isBefore(start!)) return false;
    if (end != null && day.isAfter(end!)) return false;
    return true;
  }

  /// `2026-12-02`, the form the server reads.
  static String apiDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is NotificationRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// One page of the user's notifications.
class NotificationPage {
  final List<AppNotification> items;
  final int count;
  final int page;
  final int totalPages;

  const NotificationPage({
    required this.items,
    required this.count,
    required this.page,
    required this.totalPages,
  });

  bool get hasMore => page < totalPages;

  factory NotificationPage.fromJson(Map<String, dynamic> json) {
    final results = json['results'];
    return NotificationPage(
      items: [
        if (results is List)
          for (final row in results)
            if (row is Map)
              AppNotification.fromJson(row.cast<String, dynamic>()),
      ],
      count: (json['count'] as num?)?.toInt() ?? 0,
      page: (json['current_page'] as num?)?.toInt() ?? 1,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 1,
    );
  }
}
