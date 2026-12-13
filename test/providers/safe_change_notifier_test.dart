import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class _SlowProvider extends SafeChangeNotifier {
  int loaded = 0;

  Future<void> load(Completer<void> answer) async {
    notifyListeners();
    await answer.future;
    loaded++;
    notifyListeners();
  }
}

void main() {
  test('an answer arriving after dispose is dropped, not thrown', () async {
    final provider = _SlowProvider();
    var calls = 0;
    provider.addListener(() => calls++);

    final answer = Completer<void>();
    final pending = provider.load(answer);
    expect(calls, 1);

    // Signing out disposes the provider while the request is in flight.
    provider.dispose();
    expect(provider.isDisposed, isTrue);

    answer.complete();
    await expectLater(pending, completes);
    expect(provider.loaded, 1);
    expect(calls, 1);
  });

  test('notifies listeners as usual before dispose', () {
    final provider = _SlowProvider();
    var calls = 0;
    provider.addListener(() => calls++);
    provider.notifyListeners();
    expect(calls, 1);
    expect(provider.isDisposed, isFalse);
    provider.dispose();
  });

  test('nothing in lib extends ChangeNotifier directly', () {
    final offenders = <String>[];
    final pattern = RegExp(r'\bextends ChangeNotifier\b');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('safe_change_notifier.dart')) continue;
      if (pattern.hasMatch(entity.readAsStringSync())) {
        offenders.add(entity.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Extend SafeChangeNotifier so a response arriving after sign-out '
          '(which disposes every provider) cannot throw.',
    );
  });
}
