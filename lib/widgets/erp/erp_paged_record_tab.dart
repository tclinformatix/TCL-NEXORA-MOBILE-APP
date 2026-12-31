import 'package:material_ui/material_ui.dart';

import '../../providers/common/paged_list.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../forms/custom_text_form_field.dart';
import '../general/expandable_fab.dart';
import '../general/infinite_scroll.dart';
import 'erp_tabbed_record_page.dart';
import 'erp_widgets.dart';

/// A details page's tab of rows read a page at a time, under a search box when
/// it has a [search]. [create] names the tab's button, and [actions] are
/// offered with it.
ErpRecordTab erpPagedRecordTab<T>({
  required String key,
  required String title,
  required IconData icon,
  required PagedList<T> list,
  TextEditingController? search,
  bool searching = false,
  String searchHint = '',
  required String emptyText,
  required Widget Function(T row) card,
  String? create,
  VoidCallback? onCreate,
  List<ActionButton> actions = const [],
}) => ErpRecordTab(
  key: key,
  title: title,
  icon: icon,
  paged: list,
  header: search == null
      ? null
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: ValueListenableBuilder(
            valueListenable: search,
            builder: (context, value, _) => CustomTextFormField(
              controller: search,
              hint: searchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffix: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: search.clear,
                      icon: const Icon(Icons.close_rounded),
                    ),
              maxLines: 1,
            ),
          ),
        ),
  sliver: _rows(
    list,
    icon: icon,
    emptyText: searching ? 'Nothing matches this search.' : emptyText,
    card: card,
  ),
  fab: erpFab([
    ...actions,
    if (create != null && onCreate != null)
      ActionButton(
        icon: Icons.add_rounded,
        color: AppTheme.primaryColor,
        tooltip: create,
        onPressed: onCreate,
      ),
  ]),
);

Widget _rows<T>(
  PagedList<T> list, {
  required IconData icon,
  required String emptyText,
  required Widget Function(T row) card,
}) {
  // Rows already read stay on screen while they are read again.
  if (list.items.isEmpty) {
    return erpCentredSliver(switch (list.status) {
      DataUiStatus.error => ErpMessage(
        icon: Icons.error_outline_rounded,
        text: list.error ?? 'Something went wrong.',
        onRetry: list.refresh,
      ),
      DataUiStatus.empty ||
      DataUiStatus.loaded => ErpMessage(icon: icon, text: emptyText),
      _ => const CircularProgressIndicator(),
    });
  }
  return SliverMainAxisGroup(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.only(top: 8),
        sliver: SliverList.builder(
          itemCount: list.items.length,
          itemBuilder: (context, index) => card(list.items[index]),
        ),
      ),
      PagedListFooter(list: list),
    ],
  );
}
