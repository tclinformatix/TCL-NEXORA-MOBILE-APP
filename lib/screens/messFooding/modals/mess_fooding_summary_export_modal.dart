import 'package:material_ui/material_ui.dart';

import '../../../models/messFooding/mess_fooding_header_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/mess_fooding_utils.dart';

/// A pay period's summary PDF: a first page summarising each chosen location's
/// disbursements, then each location's own report. Every location of the period
/// starts ticked.
class MessFoodingSummaryExportModal extends StatefulWidget {
  final String payPeriodName;

  /// Every header of the pay period.
  final Future<List<MessFoodingHeaderModel>> Function() loadHeaders;

  /// Downloads the PDF — [headerIds] null for the whole period — and answers
  /// whether it did; the sheet closes only then.
  final Future<bool> Function(List<int>? headerIds) onExport;

  const MessFoodingSummaryExportModal({
    super.key,
    required this.payPeriodName,
    required this.loadHeaders,
    required this.onExport,
  });

  @override
  State<MessFoodingSummaryExportModal> createState() =>
      _MessFoodingSummaryExportModalState();
}

class _MessFoodingSummaryExportModalState
    extends State<MessFoodingSummaryExportModal> {
  final _search = TextEditingController();
  final Set<int> _selected = {};
  List<MessFoodingHeaderModel> _headers = const [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final headers = await widget.loadHeaders();
      if (!mounted) return;
      setState(() {
        _headers = [...headers]
          ..sort((a, b) => a.locationName.compareTo(b.locationName));
        _selected
          ..clear()
          ..addAll(headers.map((h) => h.id));
        _loading = false;
      });
    } on ApiException catch (error) {
      _fail(error.message ?? 'Failed to load locations.');
    } catch (_) {
      _fail('Network error. Please check your connection and try again.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  List<MessFoodingHeaderModel> get _visible {
    final needle = _search.text.trim().toLowerCase();
    if (needle.isEmpty) return _headers;
    return [
      for (final header in _headers)
        if (header.locationName.toLowerCase().contains(needle)) header,
    ];
  }

  Future<void> _submit() async {
    if (_selected.isEmpty) {
      CustomToast.showToast(
        'Select at least one location.',
        type: ToastType.warning,
      );
      return;
    }
    setState(() => _submitting = true);
    // Everything ticked means "the whole period": no ids, so a header added
    // since the list loaded is not left out.
    final exported = await widget.onExport(
      _selected.length == _headers.length ? null : (_selected.toList()..sort()),
    );
    if (!mounted) return;
    if (exported) {
      Navigator.pop(context);
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visible = _visible;
    final allVisible =
        visible.isNotEmpty && visible.every((h) => _selected.contains(h.id));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  ModalHeaderSliverAppBar(
                    icon: Icons.picture_as_pdf_outlined,
                    title: 'Export Summary PDF',
                    onClose: () => Navigator.pop(context),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          const OutlinedInfoCard(
                            icon: Icons.info_outline_rounded,
                            isExpanded: true,
                            message:
                                "The first page summarises each location's "
                                'disbursements and the pay period total. It is '
                                "followed by each location's full disbursement "
                                'and collection report.',
                          ),
                          Text(
                            'Pay Period: ${widget.payPeriodName}',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_headers.isNotEmpty) ...[
                            CustomTextFormField(
                              controller: _search,
                              hint: 'Search locations...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              onChanged: (_) => setState(() {}),
                              maxLines: 1,
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${_selected.length} of ${_headers.length} '
                                    'location${_headers.length == 1 ? '' : 's'} '
                                    'selected',
                                    style: textTheme.labelLarge,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _submitting || visible.isEmpty
                                      ? null
                                      : () => setState(() {
                                          final ids = visible.map((h) => h.id);
                                          allVisible
                                              ? _selected.removeAll(ids)
                                              : _selected.addAll(ids);
                                        }),
                                  child: Text(
                                    allVisible ? 'Deselect All' : 'Select All',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_loading)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    )
                  else if (_error != null)
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: textTheme.labelLarge?.copyWith(
                              color: AppTheme.dangerColor,
                            ),
                          ),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (_headers.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No mess fooding headers found for this pay period.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final header = visible[index];
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _selected.contains(header.id),
                          onChanged: _submitting
                              ? null
                              : (value) => setState(() {
                                  value ?? false
                                      ? _selected.add(header.id)
                                      : _selected.remove(header.id);
                                }),
                          title: Text(
                            header.locationName.isEmpty
                                ? 'Header #${header.id}'
                                : header.locationName,
                          ),
                          subtitle: Text(
                            '${header.status}  •  Disbursed '
                            '${formatMessFoodingAmount(header.totalDisbursed)}',
                            style: textTheme.labelLarge,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading || _submitting || _selected.isEmpty
                    ? null
                    : _submit,
                icon: _submitting
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: Text(_submitting ? 'Exporting…' : 'Export PDF'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
