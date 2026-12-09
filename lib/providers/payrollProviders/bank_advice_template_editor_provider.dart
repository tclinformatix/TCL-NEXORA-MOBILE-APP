import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../applicationTemplateProviders/template_editor_base.dart';

/// A bank advice layout being created or edited. The draft, the live preview
/// and save are [TemplateEditorBase], shared with the application templates;
/// this adds what is particular to a salary advice letter — the number format
/// (a clerk at a Dhaka branch checks 20,83,301, not 2,083,301), the letterhead
/// switch, which defaults **off** (these print on the company's own letterhead
/// paper, so drawing one would print a second over the first), and the API the
/// draft is sent to.
class BankAdviceTemplateEditorProvider extends TemplateEditorBase {
  final BankAdviceRepository _repository;
  final int companyId;
  final BankAdviceTemplateModel? template;

  BankAdviceTemplateEditorProvider({
    required BankAdviceRepository repository,
    required this.companyId,
    required super.catalogue,
    required super.canSave,
    this.template,
    super.typingDebounce,
    super.changeDebounce,
  }) : _repository = repository {
    final source = template;
    if (source != null) {
      seedMeta(
        name: source.name,
        description: source.description,
        isActive: source.isActive,
        accentColor: source.accentColor,
        bodyFontSize: source.bodyFontSize,
      );
      _showLetterhead = source.showLetterhead;
      if (source.numberFormat == BankAdviceNumberFormat.international) {
        _numberFormat = BankAdviceNumberFormat.international;
      }
    }
    seedBlocks(source?.blocks ?? catalogue.defaultBlocks);
  }

  bool _showLetterhead = false;
  String _numberFormat = BankAdviceNumberFormat.southAsian;

  bool get showLetterhead => _showLetterhead;
  String get numberFormat => _numberFormat;

  /// The preview draws no letterhead — it shows the content the company
  /// authors, and the header band only exists on the PDF — so this needs no
  /// round trip.
  void setShowLetterhead(bool value) {
    _showLetterhead = value;
    markDirty();
  }

  /// Unlike the letterhead this changes every figure on the letter, so the
  /// preview is asked again.
  void setNumberFormat(String value) {
    if (value == _numberFormat) return;
    _numberFormat = value;
    markDirty();
    requestPreviewRefresh();
  }

  // ── what the base needs ───────────────────────────────────────────────────

  @override
  bool get isNew => template == null;

  @override
  String get noun => 'Bank Advice';

  @override
  String? get savedName => template?.name;

  @override
  String get defaultAccentHex => kBankAdviceAccentColor;

  /// The catalogue carries the schema's own defaults; the local mirror is the
  /// fallback for a catalogue that omits them.
  @override
  Map<String, Map<String, dynamic>> get blockDefaults =>
      catalogue.blockSchema.isNotEmpty
      ? catalogue.blockSchema
      : kBankAdviceBlockDefaults;

  @override
  Map<String, dynamic> buildPreviewPayload() => {
    'company': companyId,
    'name': name.trim().isEmpty ? 'Draft' : name.trim(),
    'blocks': [for (final block in blocks) block.toJson()],
    'accent_color': accentColorHex,
    'body_font_size': bodyFontSize,
    'show_letterhead': _showLetterhead,
    'number_format': _numberFormat,
  };

  @override
  Map<String, dynamic> buildSavePayload() => {
    'company': companyId,
    'name': name.trim(),
    'description': description,
    'is_active': isActive,
    'accent_color': accentColorHex,
    'body_font_size': bodyFontSize,
    'show_letterhead': _showLetterhead,
    'number_format': _numberFormat,
    'blocks': [for (final block in blocks) block.toJson()],
  };

  @override
  Future<TemplatePreviewModel> requestPreview(Map<String, dynamic> payload) =>
      _repository.previewDraft(payload);

  @override
  Future<BankAdviceTemplateModel> persist(Map<String, dynamic> payload) {
    final existing = template;
    return existing == null
        ? _repository.createTemplate(payload)
        : _repository.updateTemplate(existing.id, payload);
  }

  @override
  Future<BankAdviceTemplateModel?> save() async =>
      await super.save() as BankAdviceTemplateModel?;

  @override
  Future<void> openSamplePdf() async {
    final saved = template;
    if (saved == null) return;
    await guardSamplePdf(
      () => _repository.openSamplePdf(
        saved.id,
        fileName: 'Bank Advice - ${saved.name}.pdf',
      ),
    );
  }
}
