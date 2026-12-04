import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/error_message.dart';

void main() {
  final request = RequestOptions(path: '/x/');

  test('a refusal is told in the server\'s own words', () {
    expect(
      describeError(ApiException(statusCode: 400, message: 'Period is closed')),
      'Period is closed',
    );
  });

  test('a refusal without a message falls back', () {
    expect(
      describeError(ApiException(statusCode: 500)),
      unexpectedErrorMessage,
    );
    expect(
      describeError(ApiException(message: '  '), fallback: 'Could not save'),
      'Could not save',
    );
  });

  test('only an unreached server is a network error', () {
    for (final type in [
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      expect(
        describeError(DioException(requestOptions: request, type: type)),
        networkErrorMessage,
        reason: '$type',
      );
    }
  });

  test('anything else is not blamed on the connection', () {
    expect(
      describeError(
        DioException(requestOptions: request, type: DioExceptionType.cancel),
      ),
      unexpectedErrorMessage,
    );
    expect(describeError(TypeError()), unexpectedErrorMessage);
    expect(describeError(const FormatException('bad')), unexpectedErrorMessage);
  });
}
