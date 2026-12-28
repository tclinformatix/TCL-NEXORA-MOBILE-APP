import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../providers/safe_change_notifier.dart';

/// What the permanent sidebar remembers while [AppNavigation] swaps one
/// [AppShell] for the next on every switch: whether it is collapsed to a rail
/// (kept across launches), how far it was scrolled and which groups are open.
class ShellNavState extends SafeChangeNotifier {
  ShellNavState._();

  static final ShellNavState instance = ShellNavState._();

  static const storageKey = 'sidebar_collapsed';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  bool _collapsed = false;
  bool _loaded = false;

  /// The sidebar's scroll offset, restored when the next shell builds it.
  double sidebarOffset = 0;

  /// Keys of the groups open in the sidebar.
  final Set<String> expandedGroups = {};

  bool get collapsed => _collapsed;

  /// Reads the stored choice once; later calls do nothing.
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final stored = await _storage.read(key: storageKey) == 'true';
      if (stored != _collapsed) {
        _collapsed = stored;
        notifyListeners();
      }
    } catch (_) {
      // No keyring (a bare Linux session): the sidebar starts open.
    }
  }

  Future<void> setCollapsed(bool value) async {
    if (value == _collapsed) return;
    _collapsed = value;
    notifyListeners();
    try {
      await _storage.write(key: storageKey, value: '$value');
    } catch (_) {}
  }

  /// Forgets where the last account was in the menu. Whether the sidebar is
  /// folded is the device's choice and stays.
  void clearSession() {
    sidebarOffset = 0;
    expandedGroups.clear();
  }

  @visibleForTesting
  void resetForTest() {
    _collapsed = false;
    _loaded = false;
    clearSession();
  }
}
