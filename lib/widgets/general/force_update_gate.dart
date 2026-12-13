import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/store_update_service.dart';

/// Keeps an outdated app from being used.
///
/// Sits above the navigator and asks the store at start and on every return to
/// the app. Once it says there is a newer version, [child] is taken away until
/// a later answer says otherwise, so nothing (back button, notification tap)
/// leads past it.
///
/// A check that fails lets the user through: the store cannot answer offline or
/// for a build it did not install. It never lifts a block already in place.
class ForceUpdateGate extends StatefulWidget {
  final Widget child;

  /// For tests; the platform's own store when omitted.
  final AppUpdater? updater;

  const ForceUpdateGate({super.key, required this.child, this.updater});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate>
    with WidgetsBindingObserver {
  late final AppUpdater? _updater = widget.updater ?? AppUpdater.forPlatform();

  bool _blocked = false;
  bool _prompted = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_updater == null) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() => _run((updater) async {
    final state = await updater.check();
    if (!mounted) return;
    setState(() => _blocked = state != UpdateState.none);
    if (!_blocked || !updater.hasStorePrompt) return;

    // The store's page opens by itself once, not on every return: closing it
    // is a return too. An update under way is the exception, it is picked up.
    if (_prompted && state != UpdateState.inProgress) return;
    _prompted = true;
    await updater.prompt();
  });

  Future<void> _update() => _run((updater) => updater.update());

  /// One conversation with the store at a time.
  Future<void> _run(Future<void> Function(AppUpdater updater) action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action(_updater!);
    } catch (e) {
      debugPrint('App update: $e');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_blocked) return widget.child;
    return _updater!.hasStorePrompt
        ? _UpdateRequiredScreen(onUpdate: _update)
        : _UpdateRequiredAlert(onUpdate: _update);
  }
}

const String _title = 'Update required';
const String _message =
    'A new version of NEXORA is available. Please update to continue.';

/// What is left when the Play update page is closed without updating.
class _UpdateRequiredScreen extends StatelessWidget {
  final VoidCallback onUpdate;

  const _UpdateRequiredScreen({required this.onUpdate});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/logos/nexora_logo_no_text.png',
                  width: 96,
                  height: 96,
                ),
                const SizedBox(height: 24),
                Text(
                  _title,
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _message,
                  style: textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onUpdate, child: const Text('Update')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The iOS form: an alert with no way to dismiss it.
class _UpdateRequiredAlert extends StatelessWidget {
  final VoidCallback onUpdate;

  const _UpdateRequiredAlert({required this.onUpdate});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: CupertinoAlertDialog(
          title: const Text(_title),
          content: const Text(_message),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: onUpdate,
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }
}
