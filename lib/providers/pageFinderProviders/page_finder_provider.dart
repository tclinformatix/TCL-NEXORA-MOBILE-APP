import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/services/page_visit_store.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Remembers which pages the user opens, for the finder's Recent and
/// Frequently used lists.
///
/// It listens to [AppNavigation.destinationObserver], so every top-level
/// switch counts the same whether it came from the drawer, a notification link
/// or the finder itself. The history is per user and per device; the provider
/// is rebuilt on sign-out like every other (see `SessionScope`), so one
/// account's pages are never offered to the next.
///
/// Register it with `lazy: false` so it is listening from the start.
class PageFinderProvider extends SafeChangeNotifier {
  PageFinderProvider({
    required PageVisitStore store,
    required String? Function() userId,
    DateTime Function()? clock,
    bool observeNavigation = true,
  }) : _store = store,
       _userId = userId,
       _clock = clock ?? DateTime.now {
    if (observeNavigation) AppNavigation.destinationObserver = record;
  }

  final PageVisitStore _store;
  final String? Function() _userId;
  final DateTime Function() _clock;

  Map<String, PageVisit> _visits = {};
  String? _loadedFor;
  Future<void> _loading = Future.value();
  bool _disposed = false;

  /// Most recently opened first.
  List<String> recentRoutes({int limit = PageFinderLimits.recent}) {
    final entries = _visits.entries.toList()
      ..sort((a, b) => b.value.lastVisited.compareTo(a.value.lastVisited));
    return [for (final e in entries.take(limit)) e.key];
  }

  /// Highest [PageVisit.frecency] first. A page opened once is not "frequent",
  /// so it takes at least two visits to be listed.
  List<String> frequentRoutes({int limit = PageFinderLimits.frequent}) {
    final now = _clock();
    final entries = _visits.entries.where((e) => e.value.count >= 2).toList()
      ..sort((a, b) {
        final byScore = b.value.frecency(now).compareTo(a.value.frecency(now));
        return byScore != 0
            ? byScore
            : b.value.lastVisited.compareTo(a.value.lastVisited);
      });
    return [for (final e in entries.take(limit)) e.key];
  }

  Map<String, PageVisit> get visits => Map.unmodifiable(_visits);

  bool get hasHistory => _visits.isNotEmpty;

  /// Loads the signed-in user's history if it is not loaded yet. The provider
  /// exists before anyone signs in, so this runs when the user is first known
  /// (the finder opening, or the first page opened).
  Future<void> ensureLoaded() {
    final user = _userId();
    if (user == null) {
      if (_loadedFor != null) {
        _loadedFor = null;
        _visits = {};
        _notify();
      }
      return Future.value();
    }
    if (_loadedFor == user) return _loading;
    _loadedFor = user;
    _visits = {};
    return _loading = _load(user);
  }

  Future<void> _load(String user) async {
    final stored = await _store.read(user);
    if (_disposed || _loadedFor != user) return;
    // Pages opened while this was reading are already in memory.
    for (final entry in stored.entries) {
      final fresh = _visits[entry.key];
      _visits[entry.key] = fresh == null
          ? entry.value
          : PageVisit(
              count: entry.value.count + fresh.count,
              lastVisited: fresh.lastVisited.isAfter(entry.value.lastVisited)
                  ? fresh.lastVisited
                  : entry.value.lastVisited,
            );
    }
    _trim();
    _notify();
  }

  /// Notes that [route] was opened.
  Future<void> record(String route) async {
    final loading = ensureLoaded();
    final user = _loadedFor;
    if (user == null) return;

    final now = _clock();
    final previous = _visits[route];
    _visits[route] = previous == null
        ? PageVisit(count: 1, lastVisited: now)
        : previous.another(now);
    _trim();
    _notify();

    await loading;
    if (_disposed || _loadedFor != user) return;
    await _store.write(user, _visits);
  }

  /// Forgets everything, for the Clear action.
  Future<void> clear() async {
    await ensureLoaded();
    final user = _loadedFor;
    if (user == null) return;
    _visits = {};
    _notify();
    await _store.clear(user);
  }

  void _trim() {
    if (_visits.length <= PageFinderLimits.storedVisits) return;
    final keep = _visits.entries.toList()
      ..sort((a, b) => b.value.lastVisited.compareTo(a.value.lastVisited));
    _visits = {
      for (final e in keep.take(PageFinderLimits.storedVisits)) e.key: e.value,
    };
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // Only if it is still this provider's: a rebuilt scope registers its own
    // before the old one is disposed.
    if (AppNavigation.destinationObserver == record) {
      AppNavigation.destinationObserver = null;
    }
    super.dispose();
  }
}
