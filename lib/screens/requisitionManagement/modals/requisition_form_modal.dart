import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../models/requisitionManagement/requisition_utils_models.dart';
import '../../../providers/leaveManagementProviders/paged_option_list.dart';
import '../../../providers/requisitionManagementProviders/requisition_form_provider.dart';
import '../../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/requisition_widgets.dart';
import '../../../widgets/erp/erp_date_field.dart';

/// Create a requisition, or edit [requisition]. Pops the request body; the
/// caller sends it.
///
/// The project and "Requested By" are fixed once created.
class RequisitionFormModal extends StatefulWidget {
  final RequisitionRepository repository;
  final Map<String, String> priorities;
  final String companyId;
  final RequisitionDetail? requisition;

  const RequisitionFormModal({
    super.key,
    required this.repository,
    required this.priorities,
    required this.companyId,
    this.requisition,
  });

  @override
  State<RequisitionFormModal> createState() => _RequisitionFormModalState();
}

class _RequisitionFormModalState extends State<RequisitionFormModal> {
  late final RequisitionFormProvider _form = RequisitionFormProvider(
    repository: widget.repository,
    companyId: widget.companyId,
    projectCode: widget.requisition?.projectCode,
  );

  final _description = TextEditingController();
  final _remarks = TextEditingController();
  late final DebouncedSearchController _projectSearch;
  late final DebouncedSearchController _costCenterSearch;
  late final DebouncedSearchController _fromStoreSearch;
  late final DebouncedSearchController _toStoreSearch;
  late final DebouncedSearchController _employeeSearch;

  String? _costCenterId;
  String? _fromStoreId;
  String? _toStoreId;
  String? _requestedById;
  late String _priority;
  String? _requiredBy;
  String? _expectedDelivery;

  bool get _isEdit => widget.requisition != null;

  DebouncedSearchController _searcher<T>(
    PagedOptionList<T> list,
    PagedOptionFetcher<T> Function() fetcher,
  ) => DebouncedSearchController(
    (query) => _form.search(list, query, fetcher()),
  );

  @override
  void initState() {
    super.initState();
    _projectSearch = _searcher(_form.projects, () => _form.projectsFetcher);
    _costCenterSearch = _searcher(
      _form.costCenters,
      () => _form.costCentersFetcher,
    );
    _fromStoreSearch = _searcher(
      _form.fromStores,
      () => _form.fromStoresFetcher,
    );
    _toStoreSearch = _searcher(_form.toStores, () => _form.toStoresFetcher);
    _employeeSearch = _searcher(_form.employees, () => _form.employeesFetcher);

    final current = widget.requisition;
    _priority = current?.priority ?? 'MEDIUM';
    if (current != null) {
      _description.text = current.description ?? '';
      _remarks.text = current.remarks ?? '';
      _costCenterId = current.costCenterId;
      _fromStoreId = current.fromStoreId;
      _toStoreId = current.toStoreId;
      _requiredBy = _apiDate(current.requiredByDate);
      _expectedDelivery = _apiDate(current.expectedDeliveryDate);
      // The saved picks must show even when they are not on the first page.
      _remember(
        _costCenterSearch,
        current.costCenterId,
        current.costCenterName,
      );
      _remember(_fromStoreSearch, current.fromStoreId, current.fromStoreName);
      _remember(_toStoreSearch, current.toStoreId, current.toStoreName);
    }
    _form.load();
  }

  static String? _apiDate(DateTime? date) =>
      date == null ? null : requisitionApiDate(date);

  static void _remember(
    TextEditingController controller,
    String? id,
    String? label,
  ) {
    if (id == null || label == null) return;
    rememberFilterPick(controller, id, RequisitionOption(id: id, label: label));
  }

  @override
  void dispose() {
    _description.dispose();
    _remarks.dispose();
    _projectSearch.dispose();
    _costCenterSearch.dispose();
    _fromStoreSearch.dispose();
    _toStoreSearch.dispose();
    _employeeSearch.dispose();
    _form.dispose();
    super.dispose();
  }

  void _submit() {
    final project = _form.projects.items
        .where((p) => p.id == _form.projectCode)
        .firstOrNull;
    final picked =
        pickedFilterItem(_projectSearch)?.item as RequisitionProjectOption?;
    final projectId = (project ?? picked)?.projectId;

    final missing = [
      if (!_isEdit && projectId == null) 'Project',
      if (_costCenterId == null) 'Cost Center',
      if (_toStoreId == null) 'To Store',
    ];
    if (missing.isNotEmpty) {
      CustomToast.showToast(
        'Please select: ${missing.join(', ')}',
        type: ToastType.warning,
      );
      return;
    }
    if (_requiredBy != null &&
        _expectedDelivery != null &&
        _expectedDelivery!.compareTo(_requiredBy!) < 0) {
      CustomToast.showToast(
        'Expected delivery cannot be before the required-by date',
        type: ToastType.warning,
      );
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'project': projectId,
      if (!_isEdit && _requestedById != null) 'requested_by': _requestedById,
      'cost_center': _costCenterId,
      'from_store': _fromStoreId,
      'to_store': _toStoreId,
      'priority': _priority,
      'description': _description.text.trim(),
      'remarks': _remarks.text.trim(),
      'required_by_date': _requiredBy,
      'expected_delivery_date': _expectedDelivery,
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _form,
      builder: (context, _) {
        final loading = _form.status == DataUiStatus.loading;
        final hasProject = _form.projectCode != null;
        final projectLoading = _form.projectStatus == DataUiStatus.loading;
        const needsProject = 'Select a project first';

        return RequisitionSheetFrame(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: _isEdit ? Icons.edit_rounded : Icons.add_rounded,
              title: _isEdit ? 'Edit Requisition' : 'New Requisition',
              onClose: () => Navigator.pop(context),
            ),
            if (_form.status == DataUiStatus.error ||
                _form.projectStatus == DataUiStatus.error)
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _form.error ?? 'Failed to load the form options',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _form.load,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            SliverList.list(
              children: [
                const SizedBox(height: 8),
                if (!_isEdit) ...[
                  EntityFilterDropdown<RequisitionProjectOption>(
                    label: 'Project',
                    icon: Icons.work_outline_rounded,
                    isRequired: true,
                    defaultValue: 'Select Project',
                    isLoading: loading,
                    items: _form.projects.items,
                    displayText: (p) => '${p.label} (${p.id})',
                    idOf: (p) => p.id,
                    selectedId: _form.projectCode,
                    searchController: _projectSearch,
                    searchHint: 'Search projects',
                    hasMore: _form.projects.hasMore,
                    isLoadingMore: _form.projects.isLoadingMore,
                    onLoadMore: () =>
                        _form.loadMore(_form.projects, _form.projectsFetcher),
                    onChanged: (code) {
                      if (code == _form.projectCode) return;
                      setState(() {
                        _toStoreId = null;
                        _costCenterId = null;
                      });
                      _form.selectProject(code as String?);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                _optionField(
                  label: 'Cost Center',
                  icon: Icons.account_balance_wallet_outlined,
                  isRequired: true,
                  list: _form.costCenters,
                  fetcher: _form.costCentersFetcher,
                  search: _costCenterSearch,
                  selected: _costCenterId,
                  isLoading: projectLoading,
                  enabled: hasProject,
                  disabledHint: needsProject,
                  onChanged: (id) => setState(() => _costCenterId = id),
                ),
                const SizedBox(height: 12),
                _optionField(
                  label: 'To Store',
                  icon: Icons.store_mall_directory_outlined,
                  isRequired: true,
                  list: _form.toStores,
                  fetcher: _form.toStoresFetcher,
                  search: _toStoreSearch,
                  selected: _toStoreId,
                  isLoading: projectLoading,
                  enabled: hasProject,
                  disabledHint: needsProject,
                  onChanged: (id) => setState(() => _toStoreId = id),
                ),
                const SizedBox(height: 12),
                _optionField(
                  label: 'From Store',
                  icon: Icons.warehouse_outlined,
                  defaultValue: 'None (buy from a vendor)',
                  list: _form.fromStores,
                  fetcher: _form.fromStoresFetcher,
                  search: _fromStoreSearch,
                  selected: _fromStoreId,
                  isLoading: loading,
                  onChanged: (id) => setState(() => _fromStoreId = id),
                ),
                const SizedBox(height: 12),
                EntityFilterDropdown<MapEntry<String, String>>(
                  label: 'Priority',
                  icon: Icons.priority_high_rounded,
                  isRequired: true,
                  defaultValue: 'Select Priority',
                  items: widget.priorities.entries.toList(growable: false),
                  displayText: (e) => e.value,
                  idOf: (e) => e.key,
                  selectedId: _priority,
                  onChanged: (id) =>
                      setState(() => _priority = id as String? ?? 'MEDIUM'),
                ),
                const SizedBox(height: 12),
                if (!_isEdit) ...[
                  _optionField(
                    label: 'Requested By',
                    icon: Icons.person_outline_rounded,
                    defaultValue: 'Select Employee',
                    list: _form.employees,
                    fetcher: _form.employeesFetcher,
                    search: _employeeSearch,
                    selected: _requestedById,
                    isLoading: loading,
                    onChanged: (id) => setState(() => _requestedById = id),
                  ),
                  const SizedBox(height: 12),
                ],
                ErpDateField(
                  label: 'Required By',
                  value: _requiredBy,
                  onChanged: (v) => setState(() => _requiredBy = v),
                ),
                const SizedBox(height: 12),
                ErpDateField(
                  label: 'Expected Delivery',
                  value: _expectedDelivery,
                  firstDate: DateTime.tryParse(_requiredBy ?? ''),
                  onChanged: (v) => setState(() => _expectedDelivery = v),
                ),
                const SizedBox(height: 12),
                CustomTextFormField(
                  controller: _description,
                  label: 'Description',
                  hint: 'What is this requisition for?',
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 12),
                CustomTextFormField(
                  controller: _remarks,
                  label: 'Remarks',
                  hint: 'Anything the approvers should know',
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: loading ? null : _submit,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'Save Changes' : 'Create Requisition'),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _optionField({
    required String label,
    required IconData icon,
    required PagedOptionList<RequisitionOption> list,
    required PagedOptionFetcher<RequisitionOption> fetcher,
    required TextEditingController search,
    required String? selected,
    required ValueChanged<String?> onChanged,
    String? defaultValue,
    bool isRequired = false,
    bool isLoading = false,
    bool enabled = true,
    String? disabledHint,
  }) => EntityFilterDropdown<RequisitionOption>(
    label: label,
    icon: icon,
    isRequired: isRequired,
    defaultValue: defaultValue ?? 'Select $label',
    items: list.items,
    displayText: (o) => o.label,
    idOf: (o) => o.id,
    selectedId: selected,
    searchController: search,
    isLoading: isLoading,
    enabled: enabled,
    disabledHint: disabledHint,
    hasMore: list.hasMore,
    isLoadingMore: list.isLoadingMore,
    onLoadMore: () => _form.loadMore(list, fetcher),
    onChanged: (id) => onChanged(id as String?),
  );
}
