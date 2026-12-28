import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/daily_site_models.dart';
import '../../../models/requisitionManagement/requisition_utils_models.dart';
import '../../../models/utils_paginated_list_model.dart';
import '../../../providers/leaveManagementProviders/paged_option_list.dart';
import '../../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_endpoints.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/requisition_widgets.dart';

final _amountInput = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
];

const _decimalKeyboard = TextInputType.numberWithOptions(decimal: true);

String _plain(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

void _warn(String message) =>
    CustomToast.showToast(message, type: ToastType.warning);

/// Puts a requisition line on today's sheet: project, then one of its
/// requisitions, then one of that requisition's lines. Saves through [onSave]
/// and stays open when that fails.
class DailySiteAddModal extends StatefulWidget {
  final RequisitionRepository repository;
  final String companyId;
  final Map<String, String> headerTypes;
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const DailySiteAddModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.headerTypes,
    required this.onSave,
  });

  @override
  State<DailySiteAddModal> createState() => _DailySiteAddModalState();
}

class _DailySiteAddModalState extends State<DailySiteAddModal> {
  final _projects = PagedOptionList<RequisitionProjectOption>();
  final _requisitions = PagedOptionList<RequisitionOption>();
  List<DailySiteLineOption> _lines = const [];

  late final DebouncedSearchController _projectSearch;
  late final DebouncedSearchController _requisitionSearch;
  final _lineSearch = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _remarks = TextEditingController();

  String? _projectCode;
  String? _requisitionId;
  String? _lineId;
  String? _headerType;

  bool _loadingProjects = true;
  bool _loadingRequisitions = false;
  bool _loadingLines = false;
  bool _saving = false;

  /// What failed to load, and how to try again.
  ({String message, VoidCallback retry})? _failure;

  DailySiteLineOption? get _line =>
      _lines.where((l) => l.id == _lineId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _projectSearch = DebouncedSearchController(
      (query) => _projects.search(query, _projectPage, _redraw),
    );
    _requisitionSearch = DebouncedSearchController(
      (query) => _requisitions.search(query, _requisitionPage, _redraw),
    );
    _loadProjects();
  }

  @override
  void dispose() {
    _projectSearch.dispose();
    _requisitionSearch.dispose();
    _lineSearch.dispose();
    _paid.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<UtilsPaginatedList<T>> _page<T extends RequisitionOption>(
    String key,
    T Function(Map<String, dynamic>) parse, {
    String? projectCode,
    String? search,
    Map<String, dynamic>? pageParams,
  }) => widget.repository.fetchUtilsPage(
    endpoint: ApiEndpoints.dailySiteUtils,
    companyId: widget.companyId,
    key: key,
    parse: parse,
    projectCode: projectCode,
    search: search,
    pageParams: pageParams,
  );

  /// A failed search or "Load More" leaves what is shown as it was.
  Future<UtilsPaginatedList<RequisitionProjectOption>?> _projectPage(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      return await _page(
        'projects',
        RequisitionOption.project,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<RequisitionOption>?> _requisitionPage(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final project = _projectCode;
    if (project == null) return null;
    try {
      return await _page(
        'requisitions',
        dailySiteRequisitionOption,
        projectCode: project,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loadingProjects = true;
      _failure = null;
    });
    try {
      final page = await _page('projects', RequisitionOption.project);
      if (!mounted) return;
      _projects.setPage(page);
    } catch (_) {
      if (!mounted) return;
      _failure = (message: 'Could not load projects', retry: _loadProjects);
    }
    setState(() => _loadingProjects = false);
  }

  Future<void> _selectProject(String? code) async {
    if (code == _projectCode) return;
    _requisitionSearch.clear();
    _lineSearch.clear();
    _requisitions.reset();
    setState(() {
      _projectCode = code;
      _requisitionId = null;
      _lineId = null;
      _lines = const [];
      _failure = null;
    });
    if (code != null) await _loadRequisitions(code);
  }

  Future<void> _loadRequisitions(String code) async {
    setState(() {
      _loadingRequisitions = true;
      _failure = null;
    });
    try {
      final page = await _page(
        'requisitions',
        dailySiteRequisitionOption,
        projectCode: code,
      );
      // Another project may have been picked meanwhile.
      if (!mounted || code != _projectCode) return;
      _requisitions.setPage(page);
    } catch (_) {
      if (!mounted || code != _projectCode) return;
      _failure = (
        message: 'Could not load requisitions',
        retry: () => _loadRequisitions(code),
      );
    }
    setState(() => _loadingRequisitions = false);
  }

  Future<void> _selectRequisition(String? id) async {
    if (id == _requisitionId) return;
    _lineSearch.clear();
    setState(() {
      _requisitionId = id;
      _lineId = null;
      _lines = const [];
      _failure = null;
    });
    if (id != null) await _loadLines(id);
  }

  Future<void> _loadLines(String requisitionId) async {
    setState(() {
      _loadingLines = true;
      _failure = null;
    });
    try {
      final lines = await widget.repository.fetchDailySiteLineOptions(
        companyId: widget.companyId,
        projectCode: _projectCode!,
        requisitionId: requisitionId,
      );
      if (!mounted || requisitionId != _requisitionId) return;
      _lines = lines;
    } catch (_) {
      if (!mounted || requisitionId != _requisitionId) return;
      _failure = (
        message: 'Could not load the requisition lines',
        retry: () => _loadLines(requisitionId),
      );
    }
    setState(() => _loadingLines = false);
  }

  Future<void> _submit() async {
    final line = _line;
    final paid = double.tryParse(_paid.text);
    if (line == null) return _warn('Select a requisition line');
    if (_headerType == null) return _warn('Select a header type');
    if (paid == null) return _warn('Enter the paid amount');
    if (paid > line.amount + 0.005) {
      return _warn('Paid amount cannot be greater than the line amount');
    }

    setState(() => _saving = true);
    final saved = await widget.onSave({
      'header_type': _headerType,
      'requisition_line': line.id,
      'paid': paid,
      'remarks': _remarks.text.trim(),
    });
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = _line;
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.playlist_add_rounded,
          title: "Add to Today's Sheet",
          onClose: () => Navigator.pop(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          sliver: SliverList.list(
            children: [
              Text(
                "The line goes on today's sheet. Its requisition has to be "
                'submitted.',
                style: theme.textTheme.bodySmall,
              ),
              if (_failure != null)
                TextButton.icon(
                  onPressed: _failure!.retry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('${_failure!.message}. Retry'),
                ),
              const SizedBox(height: 12),
              EntityFilterDropdown<RequisitionProjectOption>(
                label: 'Project',
                icon: Icons.work_outline_rounded,
                isRequired: true,
                defaultValue: 'Select Project',
                items: _projects.items,
                displayText: (p) => '${p.label} (${p.id})',
                idOf: (p) => p.id,
                selectedId: _projectCode,
                searchController: _projectSearch,
                searchHint: 'Search projects',
                isLoading: _loadingProjects,
                hasMore: _projects.hasMore,
                isLoadingMore: _projects.isLoadingMore,
                onLoadMore: () => _projects.loadMore(_projectPage, _redraw),
                onChanged: (id) => _selectProject(id as String?),
              ),
              const SizedBox(height: 12),
              EntityFilterDropdown<RequisitionOption>(
                label: 'Requisition',
                icon: Icons.request_page_outlined,
                isRequired: true,
                defaultValue: 'Select Requisition',
                items: _requisitions.items,
                displayText: (r) => r.label,
                idOf: (r) => r.id,
                selectedId: _requisitionId,
                searchController: _requisitionSearch,
                searchHint: 'Search requisitions',
                enabled: _projectCode != null,
                disabledHint: 'Select a project first',
                isLoading: _loadingRequisitions,
                hasMore: _requisitions.hasMore,
                isLoadingMore: _requisitions.isLoadingMore,
                onLoadMore: () =>
                    _requisitions.loadMore(_requisitionPage, _redraw),
                onChanged: (id) => _selectRequisition(id as String?),
              ),
              const SizedBox(height: 12),
              EntityFilterDropdown<DailySiteLineOption>(
                label: 'Requisition Line',
                icon: Icons.segment_rounded,
                isRequired: true,
                defaultValue: 'Select Line',
                items: _lines,
                displayText: (l) => l.label,
                idOf: (l) => l.id,
                selectedId: _lineId,
                searchController: _lineSearch,
                searchHint: 'Search lines',
                filterLocally: true,
                enabled: _requisitionId != null,
                disabledHint: 'Select a requisition first',
                isLoading: _loadingLines,
                onChanged: (id) => setState(() => _lineId = id as String?),
              ),
              if (line != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Line amount ${requisitionMoney(line.amount)}',
                    style: theme.cardTitle,
                  ),
                ),
              const SizedBox(height: 12),
              EntityFilterDropdown<MapEntry<String, String>>(
                label: 'Header Type',
                icon: Icons.category_outlined,
                isRequired: true,
                defaultValue: 'Select Header Type',
                items: widget.headerTypes.entries.toList(growable: false),
                displayText: (e) => e.value,
                idOf: (e) => e.key,
                selectedId: _headerType,
                onChanged: (id) => setState(() => _headerType = id as String?),
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _paid,
                label: 'Paid Amount',
                hint: '0.00',
                isRequired: true,
                maxLines: 1,
                textInputType: _decimalKeyboard,
                inputFormatters: _amountInput,
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _remarks,
                label: 'Remarks',
                hint: 'Optional note',
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Adding...' : 'Add Line'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// How much of a line is on the sheet, what has been paid and approved, and a
/// remark. The amount and due follow the quantity as it is typed.
class DailySiteEditModal extends StatefulWidget {
  final DailySiteLine line;
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const DailySiteEditModal({
    super.key,
    required this.line,
    required this.onSave,
  });

  @override
  State<DailySiteEditModal> createState() => _DailySiteEditModalState();
}

class _DailySiteEditModalState extends State<DailySiteEditModal> {
  late final TextEditingController _staged;
  late final TextEditingController _paid;
  late final TextEditingController _approved;
  late final TextEditingController _remarks;
  bool _saving = false;

  DailySiteLine get _line => widget.line;

  @override
  void initState() {
    super.initState();
    _staged = TextEditingController(text: _plain(_line.stagedQuantity));
    _paid = TextEditingController(text: _plain(_line.paid));
    _approved = TextEditingController(text: _plain(_line.approved));
    _remarks = TextEditingController(text: _line.remarks ?? '');
    _staged.addListener(_redraw);
    _paid.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _staged.dispose();
    _paid.dispose();
    _approved.dispose();
    _remarks.dispose();
    super.dispose();
  }

  /// What the line would come to as typed.
  double get _amount {
    final staged = double.tryParse(_staged.text);
    return staged == null ? _line.amount : _line.amountFor(staged);
  }

  Future<void> _submit() async {
    final staged = double.tryParse(_staged.text);
    final paid = double.tryParse(_paid.text);
    final approved = double.tryParse(_approved.text);
    final requested = _line.requestedQuantity;

    if (staged == null || staged <= 0) {
      return _warn('Staged quantity must be greater than zero');
    }
    if (requested > 0 && staged > requested + 0.0005) {
      return _warn(
        'Staged quantity cannot exceed the requisitioned '
        '${requisitionQuantity(requested)}',
      );
    }
    if (paid == null) return _warn('Enter the paid amount');
    if (paid > _amount + 0.005) {
      return _warn('Paid amount cannot exceed the staged amount');
    }
    if (_approved.text.isNotEmpty && approved == null) {
      return _warn('Enter a valid approved amount');
    }

    setState(() => _saving = true);
    final saved = await widget.onSave({
      'staged_quantity': staged,
      'paid': paid,
      'approved_amount': ?approved,
      'remarks': _remarks.text.trim(),
    });
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = _line.unit == null ? '' : ' ${_line.unit}';
    final due = _amount - (double.tryParse(_paid.text) ?? 0);

    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.edit_rounded,
          title: 'Edit Line',
          onClose: () => Navigator.pop(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          sliver: SliverList.list(
            children: [
              Text(_line.title, style: theme.cardTitle),
              Text(
                '${_line.requisitionNo} · '
                '${requisitionQuantity(_line.requestedQuantity)}$unit '
                'requisitioned',
                style: theme.cardDetail,
              ),
              const SizedBox(height: 16),
              CustomTextFormField(
                controller: _staged,
                label: 'Staged Quantity',
                hint: '0',
                isRequired: true,
                maxLines: 1,
                textInputType: _decimalKeyboard,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
                ],
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _paid,
                label: 'Paid Amount',
                hint: '0.00',
                isRequired: true,
                maxLines: 1,
                textInputType: _decimalKeyboard,
                inputFormatters: _amountInput,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                children: [
                  Text(
                    'Amount ${requisitionMoney(_amount)}',
                    style: theme.cardTitle,
                  ),
                  Text(
                    'Due ${requisitionMoney(due)}',
                    style: theme.cardTitle?.copyWith(
                      color: due < -0.005 ? AppTheme.dangerColor : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _approved,
                label: 'Approved Amount',
                hint: '0.00',
                maxLines: 1,
                textInputType: _decimalKeyboard,
                inputFormatters: _amountInput,
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _remarks,
                label: 'Remarks',
                hint: 'Optional note',
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Changes'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
