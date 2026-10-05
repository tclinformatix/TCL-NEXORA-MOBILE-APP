import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

import '../models/audit_history_models.dart';
import '../utils/color_utils.dart';
import '../utils/common_primitives.dart';
import '../widgets/general/audit_history_timeline_list.dart';
import '../widgets/general/modal_header_sliver_app_bar.dart';

class AuditHistoryByIdModal extends StatefulWidget {

  final VoidCallback fetchAuditHistory;
  final String title;
  final Widget moduleHeaderWidget;
  final AuditHistoryByIdResponse<dynamic>? data;
  final DataUiStatus status;
  final String? error;

  const AuditHistoryByIdModal({
    super.key,

    required this.fetchAuditHistory,
    required this.title,
    required this.moduleHeaderWidget,
    required this.data,
    required this.status,
    this.error,
  });

  @override
  State<AuditHistoryByIdModal> createState() => _AuditHistoryByIdModalState();
}

class _AuditHistoryByIdModalState extends State<AuditHistoryByIdModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.fetchAuditHistory();
    });
  }

  Widget _pill(BuildContext context, {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: ShapeDecoration(
        color: color.withAlpha(40),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _timeline(BuildContext context, List<AuditHistoryByIdEntry> entries) {
    if (entries.isEmpty) {
      return const Center(child: Text('No history found'));
    }

    return AuditHistoryTimelineList(
      items: entries.map(AuditHistoryTimelineItem.fromByIdEntry).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final error = widget.error;
    final data = widget.data;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.history_rounded,
              titleWidget: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(widget.title),
                  if (widget.data?.totalChanges != null) ...[
                    _pill(
                      context,
                      label: '${widget.data?.totalChanges} Total Changes',
                      color: AppTheme.secondaryColor,
                    ),
                  ],
                ],
              ),
              onClose: () {
                Navigator.pop(context);
              },
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          widget.moduleHeaderWidget,
                          // _resolveHeader(moduleData),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: widget.fetchAuditHistory,
                      tooltip: 'Refresh',
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
            ),
            SliverFillRemaining(
              child: status == DataUiStatus.loading
                  ? const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CircularProgressIndicator(),
                ),
              )
                  : status == DataUiStatus.error
                  ? Center(child: Text(error ?? 'Failed to load history'))
                  : status == DataUiStatus.empty || data?.history == null
                  ? const Center(child: Text('No history found'))
                  : _timeline(context, data!.history),
            ),
          ],
        ),
      ),
    );
  }
}
