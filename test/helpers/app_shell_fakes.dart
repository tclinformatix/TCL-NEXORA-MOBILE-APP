import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:provider/provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

/// What `AppShell`'s desktop sidebar reads besides auth and permissions: a
/// wide window draws the sidebar, a narrow one only builds it as a drawer when
/// opened.
ChangeNotifierProvider<CommonPropertiesProvider>
fakeCommonPropertiesProvider() => ChangeNotifierProvider(
  create: (_) => CommonPropertiesProvider(repository: _FakeCommonRepository()),
);
