import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/applicationTemplates/template_block_models.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'template_editor_base.dart';

/// An application template (Loan, Salary Advance, Early Payout) being created
/// or edited. The draft, the live preview and save are [TemplateEditorBase];
/// this adds what is particular to an application letter — its module, the
/// company-logo and letterhead switches, and where the draft is sent.
class TemplateEditorProvider extends TemplateEditorBase {
  final ApplicationTemplateRepository _repository;
  final ApplicationTemplateModuleConfig module;
  final int companyId;
  final ApplicationTemplateModel? template;

  TemplateEditorProvider({
    required ApplicationTemplateRepository repository,
    required this.module,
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
      _showCompanyLogo = source.showCompanyLogo;
      _showLetterhead = source.showLetterhead;
    }
    seedBlocks(source?.blocks ?? catalogue.defaultBlocks);
  }

  bool _showCompanyLogo = true;
  bool _showLetterhead = true;

  bool get showCompanyLogo => _showCompanyLogo;
  bool get showLetterhead => _showLetterhead;

  void setShowCompanyLogo(bool value) {
    _showCompanyLogo = value;
    markDirty();
  }

  void setShowLetterhead(bool value) {
    _showLetterhead = value;
    markDirty();
  }

  // ── what the base needs ───────────────────────────────────────────────────

  @override
  bool get isNew => template == null;

  @override
  String get noun => module.noun;

  @override
  String? get savedName => template?.name;

  @override
  String get defaultAccentHex => kDefaultAccentColor;

  @override
  Map<String, Map<String, dynamic>> get blockDefaults => kBlockDefaults;

  /// The other module's history block is refused on save, and the payroll slip
  /// is only filled for an early payout.
  @override
  bool isBlockAddable(String type) => module.isBlockAddable(type);

  @override
  Map<String, dynamic> buildPreviewPayload() => {
    'company': companyId,
    'module': module.module,
    'name': name.trim().isEmpty ? 'Draft' : name.trim(),
    'blocks': [for (final block in blocks) block.toJson()],
    'accent_color': accentColorHex,
    'body_font_size': bodyFontSize,
    'show_company_logo': _showCompanyLogo,
    'show_letterhead': _showLetterhead,
  };

  @override
  Map<String, dynamic> buildSavePayload() => {
    'company': companyId,
    'module': module.module,
    'name': name.trim(),
    'description': description,
    'is_active': isActive,
    'accent_color': accentColorHex,
    'body_font_size': bodyFontSize,
    'show_company_logo': _showCompanyLogo,
    'show_letterhead': _showLetterhead,
    'blocks': [for (final block in blocks) block.toJson()],
  };

  @override
  Future<TemplatePreviewModel> requestPreview(Map<String, dynamic> payload) =>
      _repository.previewDraft(payload);

  @override
  Future<ApplicationTemplateModel> persist(Map<String, dynamic> payload) {
    final existing = template;
    return existing == null
        ? _repository.createTemplate(payload)
        : _repository.updateTemplate(existing.id, payload);
  }

  @override
  Future<ApplicationTemplateModel?> save() async =>
      await super.save() as ApplicationTemplateModel?;

  @override
  Future<void> openSamplePdf() async {
    final saved = template;
    if (saved == null) return;
    await guardSamplePdf(
      () => _repository.openSamplePdf(
        saved.id,
        fileName: '${module.noun} Application - ${saved.name}.pdf',
      ),
    );
  }
}
