import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/applicationTemplates/template_block_models.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// State of one template being created or edited.
///
/// Route-scoped: the editor screen creates one per visit. It owns the draft
/// (meta fields and the ordered block list), the live preview, and save.
///
/// **The preview is the server's, but not every change needs the server.** The
/// backend resolves each block on its own — placeholders substituted, field
/// selections applied — and returns `style` separately, so reordering, removing
/// a block or changing the accent colour or font size cannot change any
/// block's resolved content. Those update the preview at once from the blocks
/// already resolved (kept by block id). Only an edit to a block's own fields,
/// or adding a block, asks the server again, debounced.
class TemplateEditorProvider extends ChangeNotifier {
  final ApplicationTemplateRepository _repository;
  final ApplicationTemplateModuleConfig module;
  final int companyId;
  final TemplateCatalogue catalogue;
  final ApplicationTemplateModel? template;

  /// Whether the signed-in user may save (create or update permission).
  final bool canSave;

  final Duration _typingDebounce;
  final Duration _changeDebounce;

  TemplateEditorProvider({
    required ApplicationTemplateRepository repository,
    required this.module,
    required this.companyId,
    required this.catalogue,
    required this.canSave,
    this.template,
    Duration typingDebounce = const Duration(milliseconds: 450),
    Duration changeDebounce = const Duration(milliseconds: 150),
  }) : _repository = repository,
       _typingDebounce = typingDebounce,
       _changeDebounce = changeDebounce {
    _seed();
  }

  bool get isNew => template == null;

  // ── draft ─────────────────────────────────────────────────────────────────
  String _name = '';
  String _description = '';
  bool _isActive = true;
  bool _showCompanyLogo = true;
  bool _showLetterhead = true;
  String _accentColor = kDefaultAccentColor;
  double _bodyFontSize = kDefaultBodyFontSize;
  List<DraftBlock> _blocks = const [];
  String? _expandedBlockId;
  bool _dirty = false;
  String? _nameError;
  bool _saving = false;
  int _nextBlockId = 1;

  String get name => _name;
  String get description => _description;
  bool get isActive => _isActive;
  bool get showCompanyLogo => _showCompanyLogo;
  bool get showLetterhead => _showLetterhead;
  String get accentColorHex => _accentColor;
  Color get accentColor =>
      parseHexColor(_accentColor) ?? parseHexColor(kDefaultAccentColor)!;
  double get bodyFontSize => _bodyFontSize;
  List<DraftBlock> get blocks => _blocks;
  String? get expandedBlockId => _expandedBlockId;
  bool get isDirty => _dirty;
  String? get nameError => _nameError;
  bool get saving => _saving;

  /// What the app bar calls the template.
  String get displayName {
    final typed = _name.trim();
    if (typed.isNotEmpty) return typed;
    return template?.name ?? 'New ${module.noun} Template';
  }

  // ── preview ───────────────────────────────────────────────────────────────
  Map<String, Map<String, dynamic>> _resolvedById = const {};
  List<String> _unknownPlaceholders = const [];
  bool _previewLoading = false;
  String? _previewError;
  bool _hasPreview = false;
  int _previewToken = 0;
  Timer? _previewTimer;
  bool _disposed = false;

  bool get previewLoading => _previewLoading;
  String? get previewError => _previewError;

  /// Whether the server has rendered this draft at least once.
  bool get hasPreview => _hasPreview;
  List<String> get unknownPlaceholders => _unknownPlaceholders;

  /// The document as it stands, in the draft's current order: each block as the
  /// server last resolved it, or a `__pending` stub for one it has not seen yet.
  List<Map<String, dynamic>> get previewBlocks => [
    for (final block in _blocks)
      _resolvedById[block.id] ?? {'type': block.type, '__pending': true},
  ];

  void _seed() {
    final source = template;
    if (source != null) {
      _name = source.name;
      _description = source.description;
      _isActive = source.isActive;
      _showCompanyLogo = source.showCompanyLogo;
      _showLetterhead = source.showLetterhead;
      _accentColor = source.accentColor;
      _bodyFontSize = source.bodyFontSize;
    }
    // Nobody should be handed a blank page: a new template starts from the
    // backend's starting set, which already reads as a complete document.
    final raw = source?.blocks ?? catalogue.defaultBlocks;
    _blocks = [for (final json in raw) DraftBlock.fromJson(_newId(), json)];
    _requestPreview(immediate: true);
  }

  String _newId() => 'b${_nextBlockId++}';

  // ── meta ──────────────────────────────────────────────────────────────────

  void setName(String value) {
    _name = value;
    if (value.trim().isNotEmpty) _nameError = null;
    _markDirty();
  }

  void setDescription(String value) {
    _description = value;
    _markDirty();
  }

  void setActive(bool value) {
    _isActive = value;
    _markDirty();
  }

  void setShowCompanyLogo(bool value) {
    _showCompanyLogo = value;
    _markDirty();
  }

  void setShowLetterhead(bool value) {
    _showLetterhead = value;
    _markDirty();
  }

  /// The preview repaints from this straight away; no request is needed.
  void setAccentColor(String hex) {
    if (parseHexColor(hex) == null || hex == _accentColor) return;
    _accentColor = hex;
    _markDirty();
  }

  void setBodyFontSize(double value) {
    if (value == _bodyFontSize) return;
    _bodyFontSize = value;
    _markDirty();
  }

  // ── blocks ────────────────────────────────────────────────────────────────

  Set<String> get _usedSingletons => {
    for (final block in _blocks)
      if (catalogue.singletonBlocks.contains(block.type)) block.type,
  };

  /// Block types the "Add block" picker may offer: a singleton already on the
  /// page is gone, and so is the other module's history block.
  List<String> get addableBlockTypes {
    final used = _usedSingletons;
    return [
      for (final type in catalogue.blockTypes)
        if (!used.contains(type) && module.isBlockAddable(type)) type,
    ];
  }

  void toggleExpanded(String blockId) {
    _expandedBlockId = _expandedBlockId == blockId ? null : blockId;
    notifyListeners();
  }

  void collapseAll() {
    if (_expandedBlockId == null) return;
    _expandedBlockId = null;
    notifyListeners();
  }

  /// Appends a block of [type], opened for editing. Returns its id.
  String? addBlock(String type) {
    if (!addableBlockTypes.contains(type)) return null;
    final block = DraftBlock.blank(_newId(), type);
    _blocks = [..._blocks, block];
    _expandedBlockId = block.id;
    _markDirty();
    _requestPreview();
    return block.id;
  }

  /// Sets one field of a block. [typing] debounces longer, for keystrokes.
  void updateBlockField(
    String blockId,
    String key,
    dynamic value, {
    bool typing = false,
  }) {
    final index = _blocks.indexWhere((b) => b.id == blockId);
    if (index < 0) return;
    _blocks = [
      for (var i = 0; i < _blocks.length; i++)
        i == index ? _blocks[i].withField(key, value) : _blocks[i],
    ];
    _markDirty();
    _requestPreview(typing: typing);
  }

  void removeBlock(String blockId) {
    _blocks = [
      for (final block in _blocks)
        if (block.id != blockId) block,
    ];
    if (_expandedBlockId == blockId) _expandedBlockId = null;
    _resolvedById = {
      for (final entry in _resolvedById.entries)
        if (entry.key != blockId) entry.key: entry.value,
    };
    _markDirty();
    _refreshIfFailing();
  }

  bool canMoveBlock(String blockId, int delta) {
    final index = _blocks.indexWhere((b) => b.id == blockId);
    final target = index + delta;
    return index >= 0 && target >= 0 && target < _blocks.length;
  }

  void moveBlock(String blockId, int delta) {
    if (!canMoveBlock(blockId, delta)) return;
    final index = _blocks.indexWhere((b) => b.id == blockId);
    _move(index, index + delta);
  }

  /// [newIndex] follows `ReorderableList.onReorderItem`: it is the position
  /// the block ends up at, already adjusted for it having been lifted out.
  void reorderBlocks(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _blocks.length) return;
    if (newIndex < 0 || newIndex >= _blocks.length || newIndex == oldIndex) {
      return;
    }
    _move(oldIndex, newIndex);
  }

  void _move(int from, int to) {
    final next = List<DraftBlock>.of(_blocks);
    next.insert(to, next.removeAt(from));
    _blocks = next;
    _markDirty();
    _refreshIfFailing();
  }

  // ── preview ───────────────────────────────────────────────────────────────

  void _markDirty() {
    _dirty = true;
    notifyListeners();
  }

  /// A change that cannot alter resolved content still needs a fresh request
  /// when the last one failed: the block that broke it may be the one gone.
  void _refreshIfFailing() {
    if (_previewError != null) _requestPreview();
  }

  Map<String, dynamic> buildPreviewPayload() => {
    'company': companyId,
    'module': module.module,
    'name': _name.trim().isEmpty ? 'Draft' : _name.trim(),
    'blocks': [for (final block in _blocks) block.toJson()],
    'accent_color': _accentColor,
    'body_font_size': _bodyFontSize,
    'show_company_logo': _showCompanyLogo,
    'show_letterhead': _showLetterhead,
  };

  Map<String, dynamic> buildSavePayload() => {
    'company': companyId,
    'module': module.module,
    'name': _name.trim(),
    'description': _description,
    'is_active': _isActive,
    'accent_color': _accentColor,
    'body_font_size': _bodyFontSize,
    'show_company_logo': _showCompanyLogo,
    'show_letterhead': _showLetterhead,
    'blocks': [for (final block in _blocks) block.toJson()],
  };

  void _requestPreview({bool immediate = false, bool typing = false}) {
    _previewTimer?.cancel();
    if (immediate) {
      unawaited(refreshPreview());
      return;
    }
    _previewTimer = Timer(
      typing ? _typingDebounce : _changeDebounce,
      () => unawaited(refreshPreview()),
    );
  }

  /// Asks the server to resolve the draft. A slower earlier response never
  /// overwrites a newer one.
  Future<void> refreshPreview() async {
    _previewTimer?.cancel();
    final token = ++_previewToken;

    // The backend treats an empty block list as "use the built-in layout", so
    // there is nothing of this draft's own to draw.
    if (_blocks.isEmpty) {
      _resolvedById = const {};
      _unknownPlaceholders = const [];
      _previewError = null;
      _previewLoading = false;
      _hasPreview = true;
      _notify();
      return;
    }

    final sent = List<DraftBlock>.of(_blocks);
    _previewLoading = true;
    _notify();
    try {
      final result = await _repository.previewDraft(buildPreviewPayload());
      if (token != _previewToken || _disposed) return;
      _resolvedById = {
        for (var i = 0; i < sent.length && i < result.blocks.length; i++)
          sent[i].id: result.blocks[i],
      };
      _unknownPlaceholders = result.unknownPlaceholders;
      _previewError = null;
      _hasPreview = true;
    } on ApiException catch (e) {
      if (token != _previewToken || _disposed) return;
      _previewError = e.message ?? 'Could not render the preview.';
    } catch (_) {
      if (token != _previewToken || _disposed) return;
      _previewError = _networkError;
    }
    _previewLoading = false;
    _notify();
  }

  // ── save ──────────────────────────────────────────────────────────────────

  /// Creates or updates the template. Returns it, or null after a toast
  /// explaining why not.
  Future<ApplicationTemplateModel?> save() async {
    if (!canSave || _saving) return null;
    if (_name.trim().isEmpty) {
      _nameError = 'Template name is required.';
      notifyListeners();
      CustomToast.showToast(_nameError!, type: ToastType.warning);
      return null;
    }

    _saving = true;
    notifyListeners();
    ApplicationTemplateModel? saved;
    try {
      final payload = buildSavePayload();
      final existing = template;
      saved = existing == null
          ? await _repository.createTemplate(payload)
          : await _repository.updateTemplate(existing.id, payload);
      CustomToast.showToast(
        existing == null ? 'Template created.' : 'Template updated.',
        type: ToastType.success,
      );
      _dirty = false;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save the template.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _saving = false;
    _notify();
    return saved;
  }

  /// Opens the saved version's sample PDF.
  Future<void> openSamplePdf() async {
    final saved = template;
    if (saved == null) return;
    try {
      await _repository.openSamplePdf(
        saved.id,
        fileName: '${module.noun} Application - ${saved.name}.pdf',
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not open the sample PDF',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Could not open the sample PDF',
        type: ToastType.error,
      );
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _previewTimer?.cancel();
    super.dispose();
  }
}
