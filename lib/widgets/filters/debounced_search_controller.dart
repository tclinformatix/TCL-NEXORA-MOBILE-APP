import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A search box whose text drives a server-side search, debounced. Give every
/// paged dropdown its own, owned by the `State` that hosts it.
class DebouncedSearchController extends TextEditingController {
  final void Function(String query) onSearch;
  Timer? _timer;
  String _last = '';

  DebouncedSearchController(this.onSearch) {
    addListener(_changed);
  }

  void _changed() {
    final query = text.trim();
    if (query == _last) return;
    _last = query;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () => onSearch(query));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
