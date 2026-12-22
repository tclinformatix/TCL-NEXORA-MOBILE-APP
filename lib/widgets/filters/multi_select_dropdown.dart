import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_theme.dart';
import '../forms/custom_text_form_field.dart';

/// Closed-state, form-field-styled trigger for a multi-select picker.
///
/// Shows the currently selected items as chips (or [hint] when empty) and
/// opens whatever picker the caller wants on tap — typically
/// [showMultiSelectPickerSheet]. Used for fields whose payload is an array
/// of ids (e.g. workshift `company`/`department`/`location`), where
/// [SearchableDropdown]'s single-select model doesn't apply.
class MultiSelectField extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool isRequired;
  final bool enabled;
  final String hint;
  final List<String> selectedLabels;
  final VoidCallback? onTap;
  final bool isLoading;

  const MultiSelectField({
    super.key,
    required this.label,
    this.icon,
    this.isRequired = false,
    this.enabled = true,
    required this.hint,
    required this.selectedLabels,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: RichText(
            text: TextSpan(
              text: label,
              style: Theme.of(context).textTheme.labelLarge,
              children: [
                TextSpan(
                  text: isRequired ? ' *' : '',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppTheme.dangerColor),
                ),
              ],
            ),
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: enabled && !isLoading ? onTap : null,
          child: InputDecorator(
            decoration: InputDecoration(
              enabled: enabled,
              prefixIcon: icon != null ? Icon(icon) : null,
              suffixIcon: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : const Icon(Icons.arrow_drop_down_rounded),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: selectedLabels.isEmpty
                ? Text(
                    hint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: selectedLabels.map((l) {
                      return Chip(
                        label: Text(l, style: Theme.of(context).textTheme.labelMedium),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      );
                    }).toList(),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Opens a [MultiSelectPickerSheet] as a modal bottom sheet and returns the
/// confirmed selection, or null if dismissed without confirming.
///
/// [builder] must be provided by the caller (rather than the sheet fetching
/// its own data) so it can wrap the sheet in a `Consumer`/`context.watch` on
/// the owning provider — that's what lets a "Load More" tap inside the open
/// sheet append fresh items live, instead of only reflecting after the
/// sheet is reopened (which is a real limitation of [SearchableDropdown],
/// since its dropdown_button2 menu route snapshots items once on open).
Future<void> showMultiSelectPickerSheet(BuildContext context, {required WidgetBuilder builder}) {
  return showAppSheet<void>(
    context: context,
    // The sheet is a DraggableScrollableSheet, which only makes sense
    // pinned to the bottom of the window.
    forceSheet: true,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: builder,
  );
}

class MultiSelectPickerSheet<T> extends StatefulWidget {
  final String title;
  final List<T> items;
  final String Function(T item) displayText;
  final Object Function(T item) idOf;
  final Set<Object> initialSelectedIds;
  final ValueChanged<Set<Object>> onDone;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  const MultiSelectPickerSheet({
    super.key,
    required this.title,
    required this.items,
    required this.displayText,
    required this.idOf,
    required this.initialSelectedIds,
    required this.onDone,
    this.searchController,
    this.onSearchChanged,
    this.isLoading = false,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
  });

  @override
  State<MultiSelectPickerSheet<T>> createState() => _MultiSelectPickerSheetState<T>();
}

class _MultiSelectPickerSheetState<T> extends State<MultiSelectPickerSheet<T>> {
  late Set<Object> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = {...widget.initialSelectedIds};
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (_selectedIds.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _selectedIds.clear()),
                        child: const Text('Clear'),
                      ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),

              if (widget.searchController != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: CustomTextFormField(
                    controller: widget.searchController!,
                    hint: 'Search',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded),
                    onChanged: (v) => widget.onSearchChanged?.call(v ?? ''),
                    suffix: widget.searchController!.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: () {
                              widget.searchController!.clear();
                              widget.onSearchChanged?.call('');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
              ],

              Expanded(
                child: widget.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : widget.items.isEmpty
                        ? Center(
                            child: Text('No results found', style: Theme.of(context).textTheme.bodySmall),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: widget.items.length + (widget.hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= widget.items.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Center(
                                    child: widget.isLoadingMore
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : TextButton.icon(
                                            onPressed: widget.onLoadMore,
                                            icon: const Icon(Icons.expand_more_rounded),
                                            label: const Text('Load More'),
                                          ),
                                  ),
                                );
                              }

                              final item = widget.items[index];
                              final id = widget.idOf(item);
                              final selected = _selectedIds.contains(id);
                              return CheckboxListTile(
                                dense: true,
                                controlAffinity: ListTileControlAffinity.leading,
                                value: selected,
                                title: Text(widget.displayText(item)),
                                onChanged: (v) {
                                  setState(() {
                                    if (v == true) {
                                      _selectedIds.add(id);
                                    } else {
                                      _selectedIds.remove(id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
              ),

              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onDone(_selectedIds);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
                    child: Text('Done (${_selectedIds.length} selected)'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
