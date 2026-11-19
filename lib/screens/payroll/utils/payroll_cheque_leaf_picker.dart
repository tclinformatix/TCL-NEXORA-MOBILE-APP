import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import 'payroll_cheque_leaves.dart';

/// Which page(s) of a cheque book the cheque(s) are written on.
///
/// One consolidated cheque ([multiple] false) takes a single page, opening on
/// the book's next free one. A one-cheque-per-employee run ([multiple]) needs
/// exactly [count] pages, opening on the next [count] free ones.
///
/// Owns only the list of free pages. The choice itself is the caller's
/// [value] (zero or one id for a single page), so it survives the step being
/// left and come back to. A value that no longer fits — a page not in this
/// book, or the wrong number of pages — is replaced by the default when the
/// book, the mode or the number of cheques changes. Editing the selection
/// never re-seeds it, or a page could not be taken off.
class PayrollChequeLeafPicker extends StatefulWidget {
  /// The book whose free pages are offered; nothing is shown without one.
  final String? chequeBookId;

  /// Loads the free pages of a book, in page order. May throw: the message is
  /// shown under the field.
  final Future<List<PayrollChequeLeaf>> Function(String chequeBookId)
  loadLeaves;

  final bool multiple;

  /// Cheques this book writes (pages needed when [multiple]).
  final int count;

  /// Chosen page ids — at most one when not [multiple].
  final List<String> value;

  /// The next choice, and `{pageId: pageNumber}` for the whole book in page
  /// order (what the Review step labels pages with).
  final void Function(List<String> ids, Map<String, String> labels) onChanged;

  final bool enabled;
  final String? label;

  const PayrollChequeLeafPicker({
    super.key,
    required this.chequeBookId,
    required this.loadLeaves,
    required this.onChanged,
    required this.value,
    this.multiple = false,
    this.count = 1,
    this.enabled = true,
    this.label,
  });

  @override
  State<PayrollChequeLeafPicker> createState() =>
      _PayrollChequeLeafPickerState();
}

class _PayrollChequeLeafPickerState extends State<PayrollChequeLeafPicker> {
  final _singleSearch = TextEditingController();
  final _multiSearch = TextEditingController();

  List<PayrollChequeLeaf> _leaves = const [];
  bool _loading = false;
  String? _error;
  int _token = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PayrollChequeLeafPicker old) {
    super.didUpdateWidget(old);
    if (old.chequeBookId != widget.chequeBookId) {
      _load();
    } else if (old.multiple != widget.multiple || old.count != widget.count) {
      // Not while the tree is being built: seeding tells the controller.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _seed();
      });
    }
  }

  @override
  void dispose() {
    _token++;
    _singleSearch.dispose();
    _multiSearch.dispose();
    super.dispose();
  }

  Map<String, String> get _labels => {
    for (final leaf in _leaves) leaf.id: leaf.label,
  };

  Future<void> _load() async {
    final book = widget.chequeBookId;
    final token = ++_token;
    if (book == null) {
      setState(() {
        _leaves = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _leaves = const [];
      _loading = true;
      _error = null;
    });
    try {
      final leaves = await widget.loadLeaves(book);
      if (!mounted || token != _token) return;
      setState(() {
        _leaves = leaves;
        _loading = false;
      });
      _seed();
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() {
        _leaves = const [];
        _loading = false;
        _error = _messageOf(e);
      });
    }
  }

  /// What the server said, else a plain line — never the exception's dump.
  String _messageOf(Object error) {
    if (error is ApiException && (error.message ?? '').isNotEmpty) {
      return error.message!;
    }
    return 'Could not load the cheque pages.';
  }

  /// Opens on the book's next free page(s) — what ERP would have used — when
  /// the current choice does not fit the book.
  void _seed() {
    if (_loading || _leaves.isEmpty) return;
    final known = {for (final leaf in _leaves) leaf.id};
    final value = widget.value;
    if (widget.multiple) {
      final fits =
          value.length == math.min(widget.count, _leaves.length) &&
          value.every(known.contains);
      if (!fits) {
        widget.onChanged(payrollDefaultLeafIds(_leaves, widget.count), _labels);
      }
    } else if (value.isEmpty || !known.contains(value.first)) {
      widget.onChanged([_leaves.first.id], _labels);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.chequeBookId == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final problem = widget.multiple
        ? payrollLeafSelectionError(
            widget.value,
            widget.count,
            available: _leaves.isEmpty ? null : _leaves.length,
          )
        : null;
    final help = _error != null
        ? null
        : widget.multiple
        ? (problem ??
              '${widget.value.length} of ${widget.count} page(s) selected — '
                  'handed out in batch order, lowest page first.')
        : _leaves.isEmpty
        ? null
        : '${_leaves.length} free page(s). Opens on the next one; pick another '
              'if the book is used out of order.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.multiple ? _multi() : _single(),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _error!,
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
          ),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              help,
              style: theme.textTheme.labelLarge?.copyWith(
                color: problem != null ? AppTheme.dangerColor : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget _single() {
    return EntityFilterDropdown<PayrollChequeLeaf>(
      // Remounted per book: a stale selection from another book must not
      // linger.
      key: ValueKey('leaf-single-${widget.chequeBookId}'),
      isRequired: true,
      label: widget.label ?? 'Cheque Page',
      icon: Icons.receipt_outlined,
      defaultValue: _loading
          ? 'Loading pages…'
          : _leaves.isEmpty
          ? 'No free page in this book'
          : 'Select the page',
      enabled: widget.enabled && !_loading && _leaves.isNotEmpty,
      isLoading: _loading,
      searchController: _singleSearch,
      filterLocally: true,
      items: _leaves,
      displayText: (leaf) => leaf.label,
      idOf: (leaf) => leaf.id,
      selectedId: widget.value.isEmpty ? null : widget.value.first,
      onChanged: (id) {
        if (id == null) return;
        widget.onChanged([id as String], _labels);
      },
    );
  }

  Widget _multi() {
    final byId = {for (final leaf in _leaves) leaf.id: leaf};
    final needle = _query.trim().toLowerCase();
    return MultiSelectSearchableDropdown<PayrollChequeLeaf>(
      key: ValueKey('leaf-multi-${widget.chequeBookId}'),
      isRequired: true,
      label: widget.label ?? 'Cheque Pages',
      icon: Icons.receipt_outlined,
      enabled: widget.enabled && !_loading && _leaves.isNotEmpty,
      hint: _loading
          ? 'Loading pages…'
          : _leaves.isEmpty
          ? 'No free page in this book'
          : 'Select the pages',
      searchHint: 'Search a page number',
      isLoading: _loading,
      options: [
        for (final leaf in _leaves)
          if (needle.isEmpty || leaf.label.toLowerCase().contains(needle)) leaf,
      ],
      selectedItems: [
        for (final id in widget.value)
          if (byId[id] != null) byId[id]!,
      ],
      idOf: (leaf) => leaf.id,
      chipLabel: (leaf) => leaf.label,
      optionBuilder: (context, leaf, selected) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(leaf.label),
      ),
      searchController: _multiSearch,
      onSearchChanged: (query) => setState(() => _query = query),
      onChanged: (items) {
        // Never more pages than there are cheques: a "select all" takes the
        // first of them rather than being refused.
        final ids = [for (final leaf in items) leaf.id].take(widget.count);
        widget.onChanged(ids.toList(growable: false), _labels);
      },
    );
  }
}
