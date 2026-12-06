import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/providers/pageFinderProviders/page_finder_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';

/// Finds a page by name, like the search of a mail or messaging app: a search
/// bar on top; under it, while it is empty, the pages opened most recently and
/// most often; and, as the user types, the pages that match.
///
/// A page of its own, pushed over whatever is on screen (so back returns
/// there), not a destination in the navigation history. Choosing a page closes
/// it with the chosen [FinderPage]; the caller opens that, so the usual
/// "discard unsaved changes?" check still applies.
class PageFinderScreen extends StatefulWidget {
  const PageFinderScreen({super.key});

  @override
  State<PageFinderScreen> createState() => _PageFinderScreenState();
}

class _PageFinderScreenState extends State<PageFinderScreen> {
  final _controller = TextEditingController();

  PageFinderIndex _index = PageFinderIndex.empty;
  List<PrimaryFeatureModel>? _indexedFrom;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    context.read<PageFinderProvider>().ensureLoaded();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The index depends only on the feature list, so it is rebuilt only when
    // that is replaced (a permission change), never per keystroke.
    final features = context.watch<PermissionsProvider>().features;
    if (!identical(features, _indexedFrom)) {
      _indexedFrom = features;
      _index = PageFinderIndex.fromFeatures(features);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _query => _controller.text.trim();

  void _open(FinderPage page) => Navigator.pop(context, page);

  void _openBest() {
    final visits = context.read<PageFinderProvider>().visits;
    final results = _index.search(_query, visits: visits, limit: 1);
    if (results.isNotEmpty) _open(results.first);
  }

  @override
  Widget build(BuildContext context) {
    final finder = context.watch<PageFinderProvider>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  Expanded(
                    child: CustomTextFormField(
                      controller: _controller,
                      hint: 'Search pages',
                      autoFocus: true,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _controller.clear,
                              icon: const Icon(Icons.close_rounded, size: 20),
                            ),
                      onFieldSubmitted: (_) => _openBest(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _query.isEmpty
                  ? _idle(context, finder)
                  : _results(context, finder),
            ),
          ],
        ),
      ),
    );
  }

  // ── Search is empty ───────────────────────────────────────────────────────

  List<FinderPage> _pagesOf(List<String> routes) => [
    for (final route in routes) ?_index.pageFor(route),
  ];

  Widget _idle(BuildContext context, PageFinderProvider finder) {
    final recent = _pagesOf(finder.recentRoutes());
    final frequent = _pagesOf(finder.frequentRoutes());

    if (recent.isEmpty && frequent.isEmpty) {
      return _message(
        context,
        icon: Icons.manage_search_rounded,
        text: 'Type to find any page you can open.',
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (recent.isNotEmpty) ...[
          _sectionHeader(
            context,
            'Recent',
            trailing: TextButton(
              onPressed: finder.clear,
              child: const Text('Clear'),
            ),
          ),
          for (final page in recent) _tile(context, page, section: 'recent'),
        ],
        if (frequent.isNotEmpty) ...[
          _sectionHeader(context, 'Frequently used'),
          for (final page in frequent)
            _tile(context, page, section: 'frequent'),
        ],
      ],
    );
  }

  // ── Search has text ───────────────────────────────────────────────────────

  Widget _results(BuildContext context, PageFinderProvider finder) {
    final results = _index.search(_query, visits: finder.visits);
    if (results.isEmpty) {
      return _message(
        context,
        icon: Icons.search_off_rounded,
        text: 'No page matches “$_query”.',
      );
    }

    // Grouped under the drawer group each page sits in, best match first.
    final groups = <String, List<FinderPage>>{};
    for (final page in results) {
      groups.putIfAbsent(page.module, () => []).add(page);
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final group in groups.entries) ...[
          _sectionHeader(context, group.key),
          for (final page in group.value)
            _tile(context, page, section: 'result', highlight: true),
        ],
      ],
    );
  }

  // ── Pieces ────────────────────────────────────────────────────────────────

  Widget _message(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Theme.of(context).disabledColor),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title, {
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  /// [section] is part of the key because one page can be in Recent and in
  /// Frequently used at once, and keys must be unique within a list.
  Widget _tile(
    BuildContext context,
    FinderPage page, {
    required String section,
    bool highlight = false,
  }) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyMedium ?? const TextStyle();
    return ListTile(
      key: ValueKey('$section|${page.route}'),
      onTap: () => _open(page),
      visualDensity: VisualDensity.compact,
      leading: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withAlpha(30),
          borderRadius: BorderRadius.circular(10),
        ),
        child: SizedBox.square(
          dimension: 36,
          child: Icon(page.icon, size: 20, color: AppTheme.primaryColor),
        ),
      ),
      title: highlight
          ? Text.rich(
              TextSpan(
                children: _highlighted(
                  page.label,
                  _query,
                  base,
                  base.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            )
          : Text(page.label, style: base),
      subtitle: Text(page.module, style: theme.textTheme.labelLarge),
    );
  }
}

/// [text] split into spans, those matching any word of [query] in [hit].
List<InlineSpan> _highlighted(
  String text,
  String query,
  TextStyle plain,
  TextStyle hit,
) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final lower = text.toLowerCase();
  final marked = List<bool>.filled(text.length, false);
  for (final word in words) {
    var from = 0;
    while (true) {
      final at = lower.indexOf(word, from);
      if (at < 0) break;
      for (var i = at; i < at + word.length; i++) {
        marked[i] = true;
      }
      from = at + word.length;
    }
  }

  final spans = <InlineSpan>[];
  var start = 0;
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || marked[i] != marked[start]) {
      spans.add(
        TextSpan(
          text: text.substring(start, i),
          style: marked[start] ? hit : plain,
        ),
      );
      start = i;
    }
  }
  return spans;
}
