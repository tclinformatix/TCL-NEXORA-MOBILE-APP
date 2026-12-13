import 'package:dio/dio.dart';
import 'package:nexora/utils/api_exception.dart';

const networkErrorMessage =
    'Network error. Please check your connection and try again.';
const unexpectedErrorMessage = 'Something went wrong. Please try again.';

/// What to tell the user about [error]: the server's own message when it
/// refused, "network error" only when the server was not reached at all.
String describeError(Object error, {String? fallback}) {
  if (error is ApiException) {
    final message = error.message?.trim();
    if (message != null && message.isNotEmpty) return message;
    return fallback ?? unexpectedErrorMessage;
  }
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return networkErrorMessage;
      default:
        break;
    }
  }
  return fallback ?? unexpectedErrorMessage;
}
