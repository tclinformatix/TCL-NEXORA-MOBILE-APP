import '../../models/requisitionManagement/requisition_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The add / edit line item form. Owned by the open sheet.
///
/// A budgeted item is found by walking project work → BOQ → BOQ line, which
/// lists the items budgeted under that line with what is left of each budget.
/// A general item is picked straight from the inventory, and its project work
/// is only a tag.
class RequisitionLineFormProvider extends SafeChangeNotifier {
  static const budgeted = 'BUDGETED_BOQ_ITEMS';
  static const general = 'GENERAL_ITEMS';

  final RequisitionRepository _repository;
  final String companyId;
  final String projectCode;

  /// The line being edited; its item cannot be changed.
  final RequisitionLine? line;

  RequisitionLineFormProvider({
    required RequisitionRepository repository,
    required this.companyId,
    required this.projectCode,
    this.line,
  }) : _repository = repository,
       _itemType = line?.itemType ?? budgeted,
       _projectWorkId = line?.projectWorkId,
       _unitId = line?.unitId,
       _lineBudget = _storedBudget(line);

  /// A line carries what its budget allowed as of the requisition's last status
  /// change. There is nothing live to ask for: a line does not say which BOQ
  /// line it came from.
  static RequisitionBudgetStats? _storedBudget(RequisitionLine? line) {
    if (line == null || !line.isBudgeted) return null;
    final planned = line.boqPlannedQuantity;
    final committed = line.committedOnRequisitionDate;
    final remaining = line.remainingOnRequisitionDate;
    if (planned == null && committed == null && remaining == null) return null;
    return RequisitionBudgetStats(
      budgetQuantity: planned,
      committedQuantity: committed,
      remainingQuantity: remaining,
      unit: line.unitSymbol.isEmpty ? null : line.unitSymbol,
    );
  }

  bool _disposed = false;
  String _itemType;
  String? _projectWorkId;
  String? _boqHeaderId;
  String? _boqLineId;
  String? _unitId;
  RequisitionItemOption? _item;

  String get itemType => _itemType;
  bool get isBudgeted => _itemType == budgeted;
  bool get isEdit => line != null;
  String? get projectWorkId => _projectWorkId;
  String? get boqHeaderId => _boqHeaderId;
  String? get boqLineId => _boqLineId;
  String? get unitId => _unitId;
  RequisitionItemOption? get item => _item;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  DataUiStatus get status => _status;
  String? get error => _error;

  final units = PagedOptionList<RequisitionOption>();
  final projectWorks = PagedOptionList<RequisitionOption>();

  List<RequisitionOption> _boqHeaders = const [];
  List<RequisitionOption> _boqLines = const [];
  List<RequisitionItemOption> _items = const [];
  bool _loadingBoq = false;
  bool _loadingItems = false;
  final RequisitionBudgetStats? _lineBudget;

  List<RequisitionOption> get boqHeaders => _boqHeaders;
  List<RequisitionOption> get boqLines => _boqLines;
  List<RequisitionItemOption> get items => _items;
  bool get loadingBoq => _loadingBoq;
  bool get loadingItems => _loadingItems;

  /// What the budget allows for the item in hand: the picked item's when
  /// adding, the line's own figures when editing.
  RequisitionBudgetStats? get budget => isEdit ? _lineBudget : _item?.budget;

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final blocks = await _repository.fetchUtilsBlocks(
        companyId: companyId,
        projectCode: projectCode,
        keys: const ['unit', 'project_works'],
      );
      units.setPage(
        requisitionUtilsPage(blocks['unit'], RequisitionOption.unit),
      );
      projectWorks.setPage(
        requisitionUtilsPage(
          blocks['project_works'],
          RequisitionOption.projectWork,
        ),
      );
      _status = DataUiStatus.loaded;
    } catch (e) {
      _status = DataUiStatus.error;
      _error = _message(e);
    }
    _notify();
    // An edited line keeps its item, so there is no item list to load.
    if (!isEdit && !isBudgeted) await _loadItems();
  }

  Future<void> selectItemType(String type) async {
    if (isEdit || type == _itemType) return;
    _itemType = type;
    _projectWorkId = null;
    _clearBoq();
    _notify();
    if (!isBudgeted) await _loadItems();
  }

  void _clearBoq() {
    _boqHeaderId = null;
    _boqLineId = null;
    _boqHeaders = const [];
    _boqLines = const [];
    _items = const [];
    _item = null;
    _unitId = null;
  }

  Future<void> selectProjectWork(String? id) async {
    if (id == _projectWorkId) return;
    _projectWorkId = id;
    // For a general item the work is a tag: it changes nothing else.
    if (!isBudgeted || isEdit) {
      _notify();
      return;
    }
    _clearBoq();
    if (id == null) {
      _notify();
      return;
    }
    _loadingBoq = true;
    _notify();
    try {
      final headers = await _repository.fetchBoqHeaders(id);
      if (id != _projectWorkId) return;
      _boqHeaders = headers;
      _loadingBoq = false;
      _notify();
      // A project work usually has one BOQ: nothing to choose.
      if (headers.length == 1) await selectBoqHeader(headers.single.id);
    } catch (e) {
      if (id != _projectWorkId) return;
      _loadingBoq = false;
      _error = _message(e);
      _notify();
    }
  }

  Future<void> selectBoqHeader(String? id) async {
    if (id == _boqHeaderId) return;
    _boqHeaderId = id;
    _boqLineId = null;
    _boqLines = const [];
    _items = const [];
    _item = null;
    _unitId = null;
    if (id == null) {
      _notify();
      return;
    }
    _loadingBoq = true;
    _notify();
    try {
      final lines = await _repository.fetchBoqLines(id);
      if (id != _boqHeaderId) return;
      _boqLines = lines;
    } catch (e) {
      if (id != _boqHeaderId) return;
      _error = _message(e);
    }
    _loadingBoq = false;
    _notify();
  }

  Future<void> selectBoqLine(String? id) async {
    if (id == _boqLineId) return;
    _boqLineId = id;
    _items = const [];
    _item = null;
    _unitId = null;
    _notify();
    if (id != null) await _loadItems();
  }

  int _itemsToken = 0;

  Future<void> _loadItems() async {
    final token = ++_itemsToken;
    _loadingItems = true;
    _notify();
    try {
      final items = await _repository.fetchItems(
        itemType: _itemType,
        boqLineId: isBudgeted ? _boqLineId : null,
      );
      if (token != _itemsToken) return;
      _items = items;
    } catch (e) {
      if (token != _itemsToken) return;
      _error = _message(e);
    }
    _loadingItems = false;
    _notify();
  }

  /// Picking an item takes its unit (the budget's unit, for a budgeted one).
  void selectItem(String? id) {
    _item = _items.where((i) => i.id == id).firstOrNull;
    _unitId = _item?.unitId;
    _notify();
  }

  void selectUnit(String? id) {
    _unitId = id;
    _notify();
  }

  PagedOptionFetcher<RequisitionOption> _fetcher(
    String key,
    RequisitionOption Function(Map<String, dynamic>) parse,
  ) => (search, pageParams) async {
    try {
      return await _repository.fetchUtilsPage(
        companyId: companyId,
        projectCode: projectCode,
        key: key,
        parse: parse,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  };

  Future<void> searchUnits(String query) =>
      units.search(query, _fetcher('unit', RequisitionOption.unit), _notify);

  Future<void> loadMoreUnits() =>
      units.loadMore(_fetcher('unit', RequisitionOption.unit), _notify);

  Future<void> searchProjectWorks(String query) => projectWorks.search(
    query,
    _fetcher('project_works', RequisitionOption.projectWork),
    _notify,
  );

  Future<void> loadMoreProjectWorks() => projectWorks.loadMore(
    _fetcher('project_works', RequisitionOption.projectWork),
    _notify,
  );

  String _message(Object e) => e is ApiException && e.message != null
      ? e.message!
      : 'Failed to load the form options';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
