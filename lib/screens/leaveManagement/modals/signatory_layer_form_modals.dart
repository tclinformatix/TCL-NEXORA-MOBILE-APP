import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/leaveManagement/signatory_layer_models.dart';
import '../../../providers/leaveManagementProviders/signatory_layer_form_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/signatory_employee_picker.dart';
import '../utils/signatory_layer_utils.dart';

const _departmentHint =
    'Leave unselected to apply this signatory layer to all departments at the '
    'selected location.';

void _warn(String message) {
  CustomToast.showToast(message, type: ToastType.warning);
}

/// [items] with [extra] put first when it isn't already among them — keeps a
/// selected value displayable after a search or page change replaced the list.
List<T> _withExtra<T>(List<T> items, T? extra, Object Function(T) idOf) {
  if (extra == null || items.any((item) => idOf(item) == idOf(extra))) {
    return items;
  }
  return [extra, ...items];
}

T? _find<T>(List<T> items, Object? id, Object Function(T) idOf) {
  for (final item in items) {
    if (idOf(item) == id) return item;
  }
  return null;
}

/// Company → location → department selection shared by the three modals.
///
/// Owns the selected ids, the dropdown search controllers (with the
/// server-side search wiring the plain dropdowns lack) and the reload rules
/// when a parent selection changes. Each modal keeps its own layout.
class _FormScope {
  final SignatoryLayerFormProvider provider;

  /// Rebuilds the owning modal.
  final VoidCallback onChanged;

  int? companyId;
  int? locationId;
  int? departmentId;

  /// Selected models, kept so a dropdown can still show them once a search
  /// has replaced its option list.
  SignatoryLayerLocationModel? locationRef;
  SignatoryLayerDepartmentModel? departmentRef;

  final companySearch = TextEditingController();
  final leaveSearch = TextEditingController();
  final locationSearch = TextEditingController();
  final departmentSearch = TextEditingController();

  Timer? _leaveTimer;
  Timer? _locationTimer;
  Timer? _departmentTimer;
  String _leaveQuery = '';
  String _locationQuery = '';
  String _departmentQuery = '';

  _FormScope({
    required this.provider,
    required this.onChanged,
    this.companyId,
    this.locationRef,
    this.departmentRef,
  }) {
    locationId = locationRef?.id;
    departmentId = departmentRef?.id;
    leaveSearch.addListener(_onLeaveSearch);
    locationSearch.addListener(_onLocationSearch);
    departmentSearch.addListener(_onDepartmentSearch);
  }

  /// First load. The company-scoped lists come back in one utils call; the
  /// departments ride along when a location is already known.
  Future<void> initialize({
    bool companies = false,
    bool leave = false,
    bool location = false,
  }) async {
    provider.resetState();
    final id = companyId;
    await Future.wait([
      if (companies) provider.loadCompanies(),
      if (id != null)
        provider.loadOptions(
          companyId: id,
          locationId: locationId,
          leave: leave,
          location: location,
          department: locationId != null,
          employee: true,
        ),
    ]);
  }

  Future<void> selectCompany(int? id) async {
    if (id == companyId) return;
    companyId = id;
    locationId = null;
    departmentId = null;
    locationRef = null;
    departmentRef = null;
    _clearSearches();
    provider.clearCompanyScopedOptions();
    onChanged();
    if (id != null) {
      await provider.loadOptions(
        companyId: id,
        leave: true,
        location: true,
        employee: true,
      );
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == locationId) return;
    locationId = id;
    locationRef = id == null
        ? null
        : _find(provider.locations, id, (l) => l.id);
    departmentId = null;
    departmentRef = null;
    _departmentQuery = '';
    departmentSearch.clear();
    _locationQuery = '';
    locationSearch.clear();
    onChanged();
    final company = companyId;
    if (id != null && company != null) {
      await provider.reloadDepartments(companyId: company, locationId: id);
    } else {
      provider.clearDepartments();
    }
  }

  void selectDepartment(int? id) {
    departmentId = id;
    departmentRef = id == null
        ? null
        : _find(provider.departments, id, (d) => d.id);
    _departmentQuery = '';
    departmentSearch.clear();
    onChanged();
  }

  void _clearSearches() {
    _leaveQuery = _locationQuery = _departmentQuery = '';
    leaveSearch.clear();
    locationSearch.clear();
    departmentSearch.clear();
  }

  void _onLeaveSearch() {
    final query = leaveSearch.text.trim();
    if (query == _leaveQuery) return;
    _leaveQuery = query;
    _leaveTimer?.cancel();
    _leaveTimer = Timer(const Duration(milliseconds: 500), () {
      final id = companyId;
      if (id != null) provider.searchLeaveTypes(id, query);
    });
  }

  void _onLocationSearch() {
    final query = locationSearch.text.trim();
    if (query == _locationQuery) return;
    _locationQuery = query;
    _locationTimer?.cancel();
    _locationTimer = Timer(const Duration(milliseconds: 500), () {
      final id = companyId;
      if (id != null) provider.searchLocations(id, query);
    });
  }

  void _onDepartmentSearch() {
    final query = departmentSearch.text.trim();
    if (query == _departmentQuery) return;
    _departmentQuery = query;
    _departmentTimer?.cancel();
    _departmentTimer = Timer(const Duration(milliseconds: 500), () {
      final company = companyId;
      final location = locationId;
      if (company != null && location != null) {
        provider.searchDepartments(company, location, query);
      }
    });
  }

  void dispose() {
    _leaveTimer?.cancel();
    _locationTimer?.cancel();
    _departmentTimer?.cancel();
    companySearch.dispose();
    leaveSearch.dispose();
    locationSearch.dispose();
    departmentSearch.dispose();
  }
}

/// The signatory-department dropdown, identical in all three modals.
class _DepartmentField extends StatelessWidget {
  final _FormScope scope;
  final SignatoryLayerFormProvider provider;
  final String defaultValue;

  const _DepartmentField({
    required this.scope,
    required this.provider,
    required this.defaultValue,
  });

  @override
  Widget build(BuildContext context) {
    final companyId = scope.companyId;
    final locationId = scope.locationId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        EntityFilterDropdown<SignatoryLayerDepartmentModel>(
          label: 'Signatory Department (Optional)',
          icon: Icons.account_tree_outlined,
          defaultValue: defaultValue,
          enabled: locationId != null,
          disabledHint: 'Select a location first',
          isLoading: provider.departmentsLoading || provider.optionsLoading,
          items: _withExtra(
            provider.departments,
            scope.departmentRef,
            (d) => d.id,
          ),
          displayText: (department) => department.displayLabel,
          idOf: (department) => department.id,
          selectedId: scope.departmentId,
          searchController: scope.departmentSearch,
          hasMore: provider.departmentsHasMore,
          isLoadingMore: provider.departmentsLoadingMore,
          onLoadMore: companyId == null || locationId == null
              ? null
              : () => provider.loadMoreDepartments(companyId, locationId),
          onChanged: (value) => scope.selectDepartment(value as int?),
        ),
        Text(_departmentHint, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}

/// The location dropdown shared by create and bulk create.
class _LocationField extends StatelessWidget {
  final _FormScope scope;
  final SignatoryLayerFormProvider provider;

  const _LocationField({required this.scope, required this.provider});

  @override
  Widget build(BuildContext context) {
    final companyId = scope.companyId;
    return EntityFilterDropdown<SignatoryLayerLocationModel>(
      isRequired: true,
      label: 'Signatory Location',
      icon: Icons.location_on_outlined,
      defaultValue: 'Select Location',
      // enabled: companyId != null,
      enabled: false,
      isLoading: provider.optionsLoading,
      items: _withExtra(provider.locations, scope.locationRef, (l) => l.id),
      displayText: (location) => location.displayLabel,
      idOf: (location) => location.id,
      selectedId: scope.locationId,
      searchController: scope.locationSearch,
      hasMore: provider.locationsHasMore,
      isLoadingMore: provider.locationsLoadingMore,
      onLoadMore: companyId == null
          ? null
          : () => provider.loadMoreLocations(companyId),
      onChanged: (value) => scope.selectLocation(value as int?),
    );
  }
}

/// Chrome shared by the three modals: header, fields, one submit button.
class _FormSheet extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final String submitLabel;
  final IconData submitIcon;
  final VoidCallback onSubmit;

  const _FormSheet({
    required this.icon,
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.submitIcon,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  for (final child in children) ...[
                    child,
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: onSubmit,
                    icon: Icon(submitIcon),
                    label: Text(submitLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<String> _employeeIds(List<SignatoryLayerEmployeeModel> employees) =>
    employees.map((employee) => employee.employeeId).toList(growable: false);

// ─────────────────────────────────────────────────────────────────────────
// Create
// ─────────────────────────────────────────────────────────────────────────

/// Creates one layer. Pops `{company_leave_policy, signatory_location,
/// signatory_department?, signatories}`.
///
/// Company, leave policy and location start as the step selections of the
/// list screen but can be changed, as in the web form. The company itself is
/// never submitted — it only scopes the other lookups.
class SignatoryLayerCreateModal extends StatefulWidget {
  final SignatoryLayerCompanyModel? defaultCompany;
  final SignatoryLayerLocationModel? defaultLocation;
  final SignatoryLayerLeaveTypeModel? defaultLeaveType;

  const SignatoryLayerCreateModal({
    super.key,
    this.defaultCompany,
    this.defaultLocation,
    this.defaultLeaveType,
  });

  @override
  State<SignatoryLayerCreateModal> createState() =>
      _SignatoryLayerCreateModalState();
}

class _SignatoryLayerCreateModalState extends State<SignatoryLayerCreateModal> {
  late final SignatoryLayerFormProvider _provider;
  late final _FormScope _scope;
  SignatoryLayerLeaveTypeModel? _leaveType;
  List<SignatoryLayerEmployeeModel> _signatories = const [];

  @override
  void initState() {
    super.initState();
    _provider = context.read<SignatoryLayerFormProvider>();
    _leaveType = widget.defaultLeaveType;
    _scope = _FormScope(
      provider: _provider,
      onChanged: _refresh,
      companyId: widget.defaultCompany?.id,
      locationRef: widget.defaultLocation,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scope.initialize(companies: true, leave: true, location: true);
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _onCompanyChanged(int? id) async {
    setState(() {
      _leaveType = null;
      _signatories = const [];
    });
    await _scope.selectCompany(id);
  }

  void _submit() {
    final leaveType = _leaveType;
    final locationId = _scope.locationId;
    if (_scope.companyId == null) return _warn('Select a company');
    if (leaveType == null) return _warn('Select a leave policy');
    if (locationId == null) return _warn('Select a signatory location');
    if (_signatories.isEmpty) return _warn('Select at least one signatory');
    Navigator.pop(context, <String, dynamic>{
      'company_leave_policy': leaveType.id,
      'signatory_location': locationId,
      if (_scope.departmentId != null)
        'signatory_department': _scope.departmentId,
      'signatories': _employeeIds(_signatories),
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryLayerFormProvider>();
    final companyId = _scope.companyId;
    return _FormSheet(
      icon: Icons.layers_outlined,
      title: 'Create Signatory Layer',
      submitLabel: 'Submit',
      submitIcon: Icons.check_rounded,
      onSubmit: _submit,
      children: [
        CompanyFilterDropdown<SignatoryLayerCompanyModel>(
          isRequired: true,
          items: _withExtra(
            provider.companies,
            widget.defaultCompany,
            (c) => c.id,
          ),
          displayText: (company) => company.name,
          idOf: (company) => company.id,
          selectedId: companyId,
          searchController: _scope.companySearch,
          onChanged: (value) => _onCompanyChanged(value as int?),
        ),
        EntityFilterDropdown<SignatoryLayerLeaveTypeModel>(
          isRequired: true,
          label: 'Leave Policy',
          icon: Icons.event_note_outlined,
          defaultValue: 'Select Leave Policy',
          // enabled: companyId != null,
          enabled: false,
          isLoading: provider.optionsLoading,
          items: _withExtra(provider.leaveTypes, _leaveType, (l) => l.id),
          displayText: (leaveType) => leaveType.leaveType,
          idOf: (leaveType) => leaveType.id,
          selectedId: _leaveType?.id,
          searchController: _scope.leaveSearch,
          hasMore: provider.leaveTypesHasMore,
          isLoadingMore: provider.leaveTypesLoadingMore,
          onLoadMore: companyId == null
              ? null
              : () => provider.loadMoreLeaveTypes(companyId),
          onChanged: (value) {
            setState(() {
              _leaveType = value == null
                  ? null
                  : _find(provider.leaveTypes, value, (l) => l.id) ??
                        (_leaveType?.id == value ? _leaveType : null);
            });
            _scope.leaveSearch.clear();
          },
        ),
        _LocationField(scope: _scope, provider: provider),
        _DepartmentField(
          scope: _scope,
          provider: provider,
          defaultValue: 'All Departments (Leave Blank)',
        ),
        SignatoryEmployeePicker(
          label: 'Select Signatories',
          isRequired: true,
          enabled: companyId != null,
          disabledHint: 'Select a company first',
          isLoading: provider.optionsLoading,
          initialPage: provider.initialEmployees,
          fetchPage: (search, pageParams) async {
            final id = _scope.companyId;
            if (id == null) return null;
            return provider.fetchEmployees(
              companyId: id,
              search: search,
              pageParams: pageParams,
            );
          },
          selected: _signatories,
          onChanged: (value) => setState(() => _signatories = value),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Bulk create
// ─────────────────────────────────────────────────────────────────────────

/// One layer being drafted in the bulk form. The [key] is stable so a layer's
/// picker keeps its state when another layer is removed.
class _LayerDraft {
  final int key;
  List<SignatoryLayerEmployeeModel> signatories = const [];

  _LayerDraft(this.key);
}

/// Creates the same set of sequential layers for several leave policies at
/// once. Pops `{leave_policies, signatory_location, signatory_department?,
/// layers: [{signatories}]}` with the layers in ascending layer order.
///
/// Layers are listed newest-first, like the web form; the API takes them
/// oldest-first, so the order is flipped on submit.
class SignatoryLayerBulkCreateModal extends StatefulWidget {
  final SignatoryLayerCompanyModel? defaultCompany;
  final SignatoryLayerLocationModel? defaultLocation;
  final SignatoryLayerLeaveTypeModel? defaultLeaveType;

  const SignatoryLayerBulkCreateModal({
    super.key,
    this.defaultCompany,
    this.defaultLocation,
    this.defaultLeaveType,
  });

  @override
  State<SignatoryLayerBulkCreateModal> createState() =>
      _SignatoryLayerBulkCreateModalState();
}

class _SignatoryLayerBulkCreateModalState
    extends State<SignatoryLayerBulkCreateModal> {
  late final SignatoryLayerFormProvider _provider;
  late final _FormScope _scope;
  List<SignatoryLayerLeaveTypeModel> _leaveTypes = const [];
  final _layers = <_LayerDraft>[_LayerDraft(0)];
  int _nextLayerKey = 1;

  @override
  void initState() {
    super.initState();
    _provider = context.read<SignatoryLayerFormProvider>();
    final defaultLeaveType = widget.defaultLeaveType;
    if (defaultLeaveType != null) _leaveTypes = [defaultLeaveType];
    _scope = _FormScope(
      provider: _provider,
      onChanged: _refresh,
      companyId: widget.defaultCompany?.id,
      locationRef: widget.defaultLocation,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scope.initialize(companies: true, leave: true, location: true);
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _onCompanyChanged(int? id) async {
    setState(() {
      _leaveTypes = const [];
      for (final layer in _layers) {
        layer.signatories = const [];
      }
    });
    await _scope.selectCompany(id);
  }

  void _addLayer() {
    setState(() => _layers.add(_LayerDraft(_nextLayerKey++)));
  }

  void _removeLayer(_LayerDraft layer) {
    if (_layers.length <= 1) return;
    setState(() => _layers.remove(layer));
  }

  void _submit() {
    final locationId = _scope.locationId;
    if (_scope.companyId == null) return _warn('Select a company');
    if (locationId == null) return _warn('Select a signatory location');
    if (_leaveTypes.isEmpty) return _warn('Select at least one leave policy');
    for (var i = 0; i < _layers.length; i++) {
      if (_layers[i].signatories.isEmpty) {
        return _warn('Select at least one signatory for Layer ${i + 1}');
      }
    }
    Navigator.pop(context, <String, dynamic>{
      'leave_policies': _leaveTypes.map((l) => l.id).toList(growable: false),
      'signatory_location': locationId,
      if (_scope.departmentId != null)
        'signatory_department': _scope.departmentId,
      'layers': [
        for (final layer in _layers)
          <String, dynamic>{'signatories': _employeeIds(layer.signatories)},
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryLayerFormProvider>();
    final companyId = _scope.companyId;
    return _FormSheet(
      icon: Icons.layers_outlined,
      title: 'Bulk Create Signatory Layers',
      submitLabel: 'Submit',
      submitIcon: Icons.check_rounded,
      onSubmit: _submit,
      children: [
        CompanyFilterDropdown<SignatoryLayerCompanyModel>(
          isRequired: true,
          items: _withExtra(
            provider.companies,
            widget.defaultCompany,
            (c) => c.id,
          ),
          displayText: (company) => company.name,
          idOf: (company) => company.id,
          selectedId: companyId,
          searchController: _scope.companySearch,
          onChanged: (value) => _onCompanyChanged(value as int?),
        ),
        _LocationField(scope: _scope, provider: provider),
        _DepartmentField(
          scope: _scope,
          provider: provider,
          defaultValue: 'All Departments (Applied To All Layers)',
        ),
        MultiSelectSearchableDropdown<SignatoryLayerLeaveTypeModel>(
          label: 'Select Leave Policies',
          icon: Icons.event_note_outlined,
          isRequired: true,
          enabled: companyId != null,
          disabledHint: 'Select a company first',
          hint: 'Select leave policies…',
          searchHint: 'Search leave policies…',
          isLoading: provider.optionsLoading,
          options: provider.leaveTypes,
          selectedItems: _leaveTypes,
          idOf: (leaveType) => leaveType.id,
          chipLabel: (leaveType) => leaveType.leaveType,
          searchController: _scope.leaveSearch,
          hasMore: provider.leaveTypesHasMore,
          isLoadingMore: provider.leaveTypesLoadingMore,
          onLoadMore: companyId == null
              ? null
              : () => provider.loadMoreLeaveTypes(companyId),
          optionBuilder: (context, leaveType, _) => Text(
            leaveType.leaveType,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          onChanged: (value) => setState(() => _leaveTypes = value),
        ),
        _layersSection(provider),
      ],
    );
  }

  Widget _layersSection(SignatoryLayerFormProvider provider) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          'Signatory Approval Layers Configuration',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          'Configure each sequential layer and assign eligible '
              'signatories.',
          style: theme.textTheme.labelLarge,
        ),

        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: _addLayer,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text('Add Layer'),
          ),
        ),

        const SizedBox(height: 4,),
        // Newest layer first, as in the web form.

        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            spacing: 12,
            children: [
              for (var i = _layers.length - 1; i >= 0; i--)
                AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    child: _layerCard(provider, _layers[i], i + 1)
                ),
            ],
          ),
        ),


      ],
    );
  }

  Widget _layerCard(
    SignatoryLayerFormProvider provider,
    _LayerDraft layer,
    int number,
  ) {
    final theme = Theme.of(context);
    final count = layer.signatories.length;
    return Card(
      elevation: 0,
      key: ValueKey(layer.key),
      color: theme.brightness == Brightness.dark ? Colors.blueGrey.withAlpha(40) : null,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              spacing: 8,
              children: [
                SignatoryLayerBadge(layer: number),
                Expanded(
                  child: Text(
                    '($count Signator${count == 1 ? 'y' : 'ies'} Assigned)',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                if (_layers.length > 1)
                  TextButton.icon(
                    onPressed: () => _removeLayer(layer),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.dangerColor,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove'),
                  ),
              ],
            ),
            SignatoryEmployeePicker(
              key: ValueKey('picker-${layer.key}'),
              label: 'Signatories for Layer $number',
              hint: 'Select signatories for Layer $number…',
              enabled: _scope.companyId != null,
              disabledHint: 'Select a company first',
              isLoading: provider.optionsLoading,
              initialPage: provider.initialEmployees,
              fetchPage: (search, pageParams) async {
                final id = _scope.companyId;
                if (id == null) return null;
                return provider.fetchEmployees(
                  companyId: id,
                  search: search,
                  pageParams: pageParams,
                );
              },
              selected: layer.signatories,
              onChanged: (value) => setState(() => layer.signatories = value),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Edit
// ─────────────────────────────────────────────────────────────────────────

/// Edits a layer's department and signatories. Leave policy, layer level and
/// location are fixed. Pops the full update payload — the department key is
/// always present (`null` = all departments) because a PUT that omits it may
/// leave the previous department in place.
class SignatoryLayerEditModal extends StatefulWidget {
  final SignatoryLayerEditSeed seed;

  const SignatoryLayerEditModal({super.key, required this.seed});

  @override
  State<SignatoryLayerEditModal> createState() =>
      _SignatoryLayerEditModalState();
}

class _SignatoryLayerEditModalState extends State<SignatoryLayerEditModal> {
  late final SignatoryLayerFormProvider _provider;
  late final _FormScope _scope;
  late List<SignatoryLayerEmployeeModel> _signatories;

  @override
  void initState() {
    super.initState();
    _provider = context.read<SignatoryLayerFormProvider>();
    _signatories = widget.seed.signatories
        .map(SignatoryLayerEmployeeModel.fromSignatory)
        .toList();
    _scope = _FormScope(
      provider: _provider,
      onChanged: _refresh,
      companyId: widget.seed.companyId,
      locationRef: widget.seed.location,
      departmentRef: widget.seed.department,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope.initialize();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _submit() {
    if (_signatories.isEmpty) return _warn('Select at least one signatory');
    Navigator.pop(context, <String, dynamic>{
      'company_leave_policy': widget.seed.leavePolicy.id,
      'signatory_location': widget.seed.location.id,
      'signatory_department': _scope.departmentId,
      'signatories': _employeeIds(_signatories),
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryLayerFormProvider>();
    final seed = widget.seed;
    return _FormSheet(
      icon: Icons.edit_note_rounded,
      title: 'Edit Signatory Layer (Layer ${seed.layer})',
      submitLabel: 'Update Layer',
      submitIcon: Icons.save_rounded,
      onSubmit: _submit,
      children: [
        _summaryCard(seed),
        _DepartmentField(
          scope: _scope,
          provider: provider,
          defaultValue: 'All Departments (Default)',
        ),
        SignatoryEmployeePicker(
          label: 'Signatories',
          isRequired: true,
          isLoading: provider.optionsLoading,
          initialPage: provider.initialEmployees,
          fetchPage: (search, pageParams) => provider.fetchEmployees(
            companyId: seed.companyId,
            search: search,
            pageParams: pageParams,
          ),
          selected: _signatories,
          onChanged: (value) => setState(() => _signatories = value),
        ),
      ],
    );
  }

  Widget _summaryCard(SignatoryLayerEditSeed seed) {
    final theme = Theme.of(context);
    Widget item(String label, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        value,
      ],
    );
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.blueGrey.withAlpha(40),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            item(
              'Leave Policy',
              Text(
                seed.leavePolicy.leaveType,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            item('Layer Level', SignatoryLayerBadge(layer: seed.layer)),
            item(
              'Location',
              Text(
                seed.location.name,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
