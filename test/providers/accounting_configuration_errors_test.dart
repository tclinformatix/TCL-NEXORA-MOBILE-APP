import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/error_message.dart';
import 'package:toastification/toastification.dart';

/// A repository whose every call fails with [error].
class _FailingRepository extends Fake
    implements AcountingConfigurationRepository {
  Object error;

  _FailingRepository(this.error);

  @override
  Future<void> deleteConfig(String primaryKey) async => throw error;

  @override
  Future<AccountingConfig> fetchConfig(String primaryKey) async => throw error;
}

void main() {
  Future<AccountingConfigurationProvider> withToasts(
    WidgetTester tester,
    Object error,
    Future<void> Function(AccountingConfigurationProvider provider) act,
  ) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    final provider = AccountingConfigurationProvider(
      repository: _FailingRepository(error),
    );
    await act(provider);
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    return provider;
  }

  group('deleting the accounting configuration', () {
    testWidgets('a refusal shows the server\'s reason', (tester) async {
      late bool deleted;
      final provider = await withToasts(
        tester,
        ApiException(
          statusCode: 400,
          message: 'Vouchers are posted against it',
        ),
        (p) async => deleted = await p.deleteConfig(primaryKey: 'c-1'),
      );

      expect(deleted, isFalse);
      expect(provider.configError, 'Vouchers are posted against it');
    });

    testWidgets('an unreached server is a network error', (tester) async {
      final provider = await withToasts(
        tester,
        DioException(
          requestOptions: RequestOptions(path: '/x/'),
          type: DioExceptionType.connectionError,
        ),
        (p) => p.deleteConfig(primaryKey: 'c-1'),
      );

      expect(provider.configError, networkErrorMessage);
    });

    testWidgets('an answer the app cannot read is not blamed on the network', (
      tester,
    ) async {
      final provider = await withToasts(
        tester,
        TypeError(),
        (p) => p.deleteConfig(primaryKey: 'c-1'),
      );

      expect(provider.configError, unexpectedErrorMessage);
    });
  });

  group('loading the accounting configuration', () {
    testWidgets('a refusal shows the server\'s reason', (tester) async {
      final provider = await withToasts(
        tester,
        ApiException(statusCode: 403, message: 'Not your company'),
        (p) => p.fetchConfig(primaryKey: 'c-1'),
      );
      expect(provider.configError, 'Not your company');
    });

    testWidgets('an unexpected failure says so', (tester) async {
      final provider = await withToasts(
        tester,
        StateError('boom'),
        (p) => p.fetchConfig(primaryKey: 'c-1'),
      );
      expect(provider.configError, unexpectedErrorMessage);
    });
  });
}
