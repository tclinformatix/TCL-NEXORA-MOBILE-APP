import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';

/// Where the pages a user opens are remembered between launches, per user, on
/// this device.
abstract class PageVisitStore {
  Future<Map<String, PageVisit>> read(String userId);
  Future<void> write(String userId, Map<String, PageVisit> visits);
  Future<void> clear(String userId);
}

/// Keeps the visits as one small JSON value (at most
/// [PageFinderLimits.storedVisits] pages) in the same store the theme
/// preference uses. A relational store would add a dependency and a schema to
/// look up a list that is capped at a hundred entries and read whole.
class SecurePageVisitStore implements PageVisitStore {
  const SecurePageVisitStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;

  static String _key(String userId) => 'page_finder_visits_$userId';

  @override
  Future<Map<String, PageVisit>> read(String userId) async {
    try {
      final raw = await _storage.read(key: _key(userId));
      if (raw == null || raw.isEmpty) return {};
      final json = jsonDecode(raw);
      if (json is! Map) return {};
      return {
        for (final entry in json.entries)
          if (entry.key is String && PageVisit.fromJson(entry.value) != null)
            entry.key as String: PageVisit.fromJson(entry.value)!,
      };
    } on Object {
      // Unreadable or corrupt: start the history over rather than fail.
      return {};
    }
  }

  @override
  Future<void> write(String userId, Map<String, PageVisit> visits) async {
    try {
      await _storage.write(
        key: _key(userId),
        value: jsonEncode({
          for (final entry in visits.entries) entry.key: entry.value.toJson(),
        }),
      );
    } on Object {
      // A history that could not be saved is not worth an error.
    }
  }

  @override
  Future<void> clear(String userId) async {
    try {
      await _storage.delete(key: _key(userId));
    } on Object {
      // See [write].
    }
  }
}

/// The sizes the finder keeps to.
class PageFinderLimits {
  PageFinderLimits._();

  /// Pages remembered; the least recently opened go first.
  static const int storedVisits = 100;
  static const int recent = 8;
  static const int frequent = 6;
}
