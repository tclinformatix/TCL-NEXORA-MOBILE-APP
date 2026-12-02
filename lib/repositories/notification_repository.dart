import 'package:dio/dio.dart';

import '../models/notifications/notification_models.dart';
import '../services/api_service.dart';
import '../services/live_socket.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';

/// The signed-in user's notifications on the HRM server.
///
/// The REST list knows only pages; narrowing by date is something only the live
/// socket's `fetch-notifications` does, so a [NotificationRange] is read over
/// [LiveSocket] (the web does the same) and everything else over REST.
class NotificationRepository {
  final ApiService _apiService;
  final LiveSocket? _live;

  const NotificationRepository({
    required ApiService apiService,
    LiveSocket? live,
  }) : _apiService = apiService,
       _live = live;

  static const int pageSize = 20;

  /// One page, newest first; only the unread ones with [unreadOnly], only those
  /// sent on the days of [range] when it has any.
  Future<NotificationPage> fetchPage({
    int page = 1,
    bool unreadOnly = false,
    int size = pageSize,
    NotificationRange? range,
  }) async {
    if (range != null && !range.isEmpty) {
      return _fetchRange(page, unreadOnly, size, range);
    }
    final response = await _apiService.get(
      unreadOnly
          ? ApiEndpoints.userUnreadNotifications
          : ApiEndpoints.userNotifications,
      queryParams: {'page': page, 'page_size': size},
    );
    return NotificationPage.fromJson(
      _body(response, 'Failed to load notifications'),
    );
  }

  Future<NotificationPage> _fetchRange(
    int page,
    bool unreadOnly,
    int size,
    NotificationRange range,
  ) async {
    final live = _live;
    if (live == null) {
      throw ApiException(message: 'Date filters need the live connection.');
    }
    try {
      final reply = await live.request({
        'action': 'fetch-notifications',
        'page': page,
        'page_size': size,
        'unread_only': unreadOnly,
        if (range.start != null)
          'start_date': NotificationRange.apiDate(range.start!),
        if (range.end != null)
          'end_date': NotificationRange.apiDate(range.end!),
      });
      final body = reply['notifications'];
      if (body is! Map) {
        throw ApiException(message: 'Invalid response from the server');
      }
      return NotificationPage.fromJson(body.cast<String, dynamic>());
    } on LiveSocketException catch (error) {
      throw ApiException(
        message:
            'Filtering by date needs a live connection to the server. '
            '${error.message}',
      );
    }
  }

  /// How many notifications are unread: the unread list's own count.
  Future<int> fetchUnreadCount() async {
    final page = await fetchPage(unreadOnly: true, size: 1);
    return page.count;
  }

  /// Marks the given records read ([AppNotification.id]), or every unread one.
  ///
  /// The server reads a form, not JSON, and refuses an empty id list even to
  /// mark everything, so [all] sends a blank id beside `mark_all`, as the web
  /// does.
  Future<void> markRead(List<int> ids, {bool all = false}) async {
    final response = await _apiService.dio.put<dynamic>(
      ApiEndpoints.markNotificationsRead,
      data: FormData.fromMap({
        'notification_ids': all ? [''] : [for (final id in ids) '$id'],
        if (all) 'mark_all': 'true',
      }),
      options: Options(
        contentType: Headers.multipartFormDataContentType,
        extra: const {'requiresAuth': true},
      ),
    );
    _body(response, 'Failed to mark notifications as read');
  }

  Map<String, dynamic> _body(Response<dynamic> response, String fallback) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? fallback,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid response from the server',
      );
    }
    return decoded;
  }
}
