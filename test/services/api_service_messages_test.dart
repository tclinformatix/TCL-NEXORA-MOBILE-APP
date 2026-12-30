import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';

import '../helpers/fake_server.dart';

/// What the user is told about a refusal comes from the server's own words.
void main() {
  late ApiService api;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    api = ApiService(authStorage: AuthStorage(), dio: FakeServer().dio());
  });

  tearDown(() => api.dispose());

  test("the app's own `error` wins, then `message`", () {
    expect(
      api.extractMessage({
        'error': 'Pay period is locked',
        'message': 'x',
        'detail': 'y',
      }),
      'Pay period is locked',
    );
    expect(api.extractMessage({'message': 'Saved', 'detail': 'y'}), 'Saved');
    expect(
      api.extractMessage({'messsage': 'Misspelt but meant'}),
      'Misspelt but meant',
    );
  });

  test('a validation error keeps only its text', () {
    expect(
      api.extractMessage({
        'error': "[ErrorDetail(string='Amount too high', code='invalid')]",
      }),
      'Amount too high',
    );
  });

  test('text quoted with double quotes, as it holds a quote itself', () {
    expect(
      api.extractMessage({
        'error':
            'Validation error: {\'name\': [ErrorDetail(string="Unit of measure '
            'with name \'kg\' already exists for this company.", '
            "code='invalid')]}",
      }),
      "Unit of measure with name 'kg' already exists for this company.",
    );
  });

  test('a message that only mentions string= is left whole', () {
    expect(
      api.extractMessage({'error': 'Bad query string= given'}),
      'Bad query string= given',
    );
  });

  test("DRF's own refusals say `detail`", () {
    expect(
      api.extractMessage({
        'detail': 'You do not have permission to perform this action.',
      }),
      'You do not have permission to perform this action.',
    );
    expect(
      api.extractMessage({
        'detail': 'Request was throttled. Expected available in 3 seconds.',
      }),
      startsWith('Request was throttled'),
    );
  });

  test('nothing readable is null', () {
    expect(api.extractMessage({'detail': ''}), isNull);
    expect(
      api.extractMessage({
        'detail': ['a', 'b'],
      }),
      isNull,
    );
    expect(api.extractMessage(['not', 'a', 'map']), isNull);
    expect(api.extractMessage(null), isNull);
  });
}
