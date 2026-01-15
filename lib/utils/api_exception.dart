class ApiException implements Exception {
  final int? statusCode;
  final String? message;
  final Map<String, dynamic>? details;

  /// Exception thrown when an API request fails.
  ///
  /// [statusCode] is the HTTP status code of the response.
  /// [message] is the error message.
  /// [details] is an optional map of details about the error.
  ApiException({this.statusCode, this.message, this.details});

  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message, details: $details)';
}
