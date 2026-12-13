import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/applicationTemplates/template_block_models.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// State of one document template being created or edited, whatever the
/// document is — an application letter or a bank advice.
///
/// Route-scoped: the editor screen creates one per visit. It owns the draft
/// (meta fields and the ordered block list), the live preview, and save. What
/// differs between documents is only *where the draft goes*: how it is
/// previewed, saved and printed as a sample, which blocks may be added, and
/// the document's own extra settings. Those are the abstract members; a
/// subclass seeds itself from its saved template in its constructor body
/// ([seedMeta], then [seedBlocks]).
///
/// **The preview is the server's, but not every change needs the server.** The
/// backend resolves each block on its own — placeholders substituted, field
/// selections applied — and returns `style` separately, so reordering, removing
/// a block or changing the accent colour or font size cannot change any
/// block's resolved content. Those update the preview at once from the blocks
/// already resolved (kept by block id). Only an edit to a block's own fields,
/// or adding a block, asks the server again, debounced.
abstract class TemplateEditorBase extends SafeChangeNotifier {
  final TemplateCatalogue catalogue;

  /// Whether the signed-in user may save (create or update permission).
  final bool canSave;

  final Duration _typingDebounce;
  final Duration _changeDebounce;

  TemplateEditorBase({
    required this.catalogue,
    required this.canSave,
    Duration typingDebounce = const Duration(milliseconds: 450),
    Duration changeDebounce = const Duration(milliseconds: 150),
  }) : _typingDebounce = typingDebounce,
       _changeDebounce = changeDebounce;

  // ── what a document supplies ──────────────────────────────────────────────

  /// Whether this draft has never been saved.
  bool get isNew;

  /// "Salary Advance", "Bank Advice" — for the default title and the hints.
  String get noun;

  /// The saved template's name, while there is one.
  String? get savedName;

  /// The accent the document starts with and falls back to.
  String get defaultAccentHex;

  /// `{type: {field: default}}` for a newly added block.
  Map<String, Map<String, dynamic>> get blockDefaults;

  /// Whether the "Add block" picker may offer [type]. Singletons already on
  /// the page are dealt with by the base.
  bool isBlockAddable(String type) => true;

  Map<String, dynamic> buildPreviewPayload();
  Map<String, dynamic> buildSavePayload();

  Future<TemplatePreviewModel> requestPreview(Map<String, dynamic> payload);

  /// Creates or updates; returns the saved model.
  Future<Object> persist(Map<String, dynamic> payload);

  /// Opens the saved version's sample PDF.
  Future<void> openSamplePdf();

  // ── draft ─────────────────────────────────────────────────────────────────
  String _name = '';
  String _description = '';
  bool _isActive = true;
  late String _accentColor = defaultAccentHex;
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
  String get accentColorHex => _accentColor;
  Color get accentColor =>
      parseHexColor(_accentColor) ?? parseHexColor(defaultAccentHex)!;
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
    return savedName ?? 'New $noun Template';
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

  // ── seeding ───────────────────────────────────────────────────────────────

  @protected
  void seedMeta({
    required String name,
    required String description,
    required bool isActive,
    required String accentColor,
    required double bodyFontSize,
  }) {
    _name = name;
    _description = description;
    _isActive = isActive;
    _accentColor = accentColor;
    _bodyFontSize = bodyFontSize;
  }

  /// Fills the block list and asks for the first preview. Nobody should be
  /// handed a blank page: a new template starts from the backend's starting
  /// set, which already reads as a complete document.
  @protected
  void seedBlocks(List<Map<String, dynamic>> raw) {
    _blocks = [
      for (final json in raw)
        DraftBlock.fromJson(_newId(), json, defaults: blockDefaults),
    ];
    _requestPreview(immediate: true);
  }

  String _newId() => 'b${_nextBlockId++}';

  // ── meta ──────────────────────────────────────────────────────────────────

  void setName(String value) {
    _name = value;
    if (value.trim().isNotEmpty) _nameError = null;
    markDirty();
  }

  void setDescription(String value) {
    _description = value;
    markDirty();
  }

  void setActive(bool value) {
    _isActive = value;
    markDirty();
  }

  /// The preview repaints from this straight away; no request is needed.
  void setAccentColor(String hex) {
    if (parseHexColor(hex) == null || hex == _accentColor) return;
    _accentColor = hex;
    markDirty();
  }

  void setBodyFontSize(double value) {
    if (value == _bodyFontSize) return;
    _bodyFontSize = value;
    markDirty();
  }

  /// A subclass calls this from its own setters.
  @protected
  void markDirty() {
    _dirty = true;
    notifyListeners();
  }

  // ── blocks ────────────────────────────────────────────────────────────────

  Set<String> get _usedSingletons => {
    for (final block in _blocks)
      if (catalogue.singletonBlocks.contains(block.type)) block.type,
  };

  /// Block types the "Add block" picker may offer: a singleton already on the
  /// page is gone, and so is anything the document itself rules out.
  List<String> get addableBlockTypes {
    final used = _usedSingletons;
    return [
      for (final type in catalogue.blockTypes)
        if (!used.contains(type) && isBlockAddable(type)) type,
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
    final block = DraftBlock.blank(_newId(), type, defaults: blockDefaults);
    _blocks = [..._blocks, block];
    _expandedBlockId = block.id;
    markDirty();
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
    markDirty();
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
    markDirty();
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
    markDirty();
    _refreshIfFailing();
  }

  // ── preview ───────────────────────────────────────────────────────────────

  /// A change that cannot alter resolved content still needs a fresh request
  /// when the last one failed: the block that broke it may be the one gone.
  void _refreshIfFailing() {
    if (_previewError != null) _requestPreview();
  }

  /// Re-renders after a change to a setting that *can* alter resolved content
  /// (a number format changes every figure on a bank advice).
  @protected
  void requestPreviewRefresh() => _requestPreview();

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
      final result = await requestPreview(buildPreviewPayload());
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
  Future<Object?> save() async {
    if (!canSave || _saving) return null;
    if (_name.trim().isEmpty) {
      _nameError = 'Template name is required.';
      notifyListeners();
      CustomToast.showToast(_nameError!, type: ToastType.warning);
      return null;
    }

    _saving = true;
    notifyListeners();
    Object? saved;
    try {
      final creating = isNew;
      saved = await persist(buildSavePayload());
      CustomToast.showToast(
        creating ? 'Template created.' : 'Template updated.',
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

  /// Shared failure handling for [openSamplePdf] implementations.
  @protected
  Future<void> guardSamplePdf(Future<void> Function() open) async {
    try {
      await open();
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
