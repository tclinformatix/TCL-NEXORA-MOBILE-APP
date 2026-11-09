/// The block types an application template may contain, and the starting value
/// of each one's fields.
///
/// Mirrors `BLOCK_SCHEMA` in `service_payroll/utils/application_templates/blocks.py`,
/// which is the authority: the backend refuses on save and on preview anything
/// outside it, and fills a missing key from the same defaults. A block added in
/// the editor is seeded from here so the form shows what the document will
/// actually do (a new letterhead really does print the logo) rather than a
/// blank that the backend then quietly overrides.
const Map<String, Map<String, dynamic>> kBlockDefaults = {
  'letterhead': {'show_logo': true, 'show_address': true, 'align': 'center'},
  'ref_date': {
    'ref_format': '{{module_short}}/{{record_id}}/{{year}}',
    'show_date': true,
  },
  'recipient': {'text': 'The Management'},
  'subject': {'text': 'Application for {{module_name}}'},
  'salutation': {'text': 'Dear Sir/Madam,'},
  'body': {'text': ''},
  'request_details': {'fields': <String>[]},
  'payroll_breakdown': {
    'show_allowances': true,
    'show_deductions': true,
    'show_taxes': true,
    'show_outstanding': true,
  },
  'loan_history': {'show_status': true, 'include_closed': true, 'limit': 10},
  'advance_history': {'show_status': true, 'include_closed': true, 'limit': 10},
  'salary_context': {'fields': <String>[]},
  'declaration': {'text': ''},
  'signatories': {'show_pending': true, 'show_comments': true},
  'applicant_signature': {'label': 'Signature of Applicant'},
  'note': {'text': ''},
  'spacer': {'height': 12},
};

/// Bounds the backend enforces (`MAX_HISTORY_LIMIT`, `MAX_SPACER_HEIGHT`).
const int kHistoryLimitMax = 50;
const int kSpacerHeightMax = 200;

/// A block in the editor. [id] is local — it never reaches the server — and is
/// what keeps a tile's identity (its expanded state, its text controllers)
/// attached to the right block while the list is reordered.
class DraftBlock {
  final String id;
  final String type;
  final Map<String, dynamic> fields;

  const DraftBlock({
    required this.id,
    required this.type,
    required this.fields,
  });

  /// A block from the server (or the catalogue's starting set). Missing keys
  /// are filled from the schema defaults — [defaults] when the document is not
  /// an application template (a bank advice has its own block schema), else
  /// [kBlockDefaults].
  factory DraftBlock.fromJson(
    String id,
    Map<String, dynamic> json, {
    Map<String, Map<String, dynamic>> defaults = kBlockDefaults,
  }) {
    final type = json['type']?.toString() ?? '';
    return DraftBlock(
      id: id,
      type: type,
      fields: {
        ..._cloneFields(defaults[type]),
        for (final entry in json.entries)
          if (entry.key != 'type') entry.key: _cloneValue(entry.value),
      },
    );
  }

  /// A brand-new block of [type], with every field at its default.
  factory DraftBlock.blank(
    String id,
    String type, {
    Map<String, Map<String, dynamic>> defaults = kBlockDefaults,
  }) => DraftBlock(id: id, type: type, fields: _cloneFields(defaults[type]));

  DraftBlock withField(String key, dynamic value) =>
      DraftBlock(id: id, type: type, fields: {...fields, key: value});

  /// The wire form: `{type, ...fields}`.
  Map<String, dynamic> toJson() => {'type': type, ...fields};

  String text(String key) => fields[key]?.toString() ?? '';

  bool flag(String key) => fields[key] == true;

  int integer(String key, int fallback) {
    final value = fields[key];
    return value is int ? value : int.tryParse('$value') ?? fallback;
  }

  List<String> list(String key) {
    final value = fields[key];
    return value is List ? [for (final e in value) e.toString()] : const [];
  }
}

Map<String, dynamic> _cloneFields(Map<String, dynamic>? source) => {
  if (source != null)
    for (final entry in source.entries) entry.key: _cloneValue(entry.value),
};

dynamic _cloneValue(dynamic value) =>
    value is List ? List<dynamic>.of(value) : value;
