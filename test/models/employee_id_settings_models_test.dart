import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/employee_id_settings_models.dart';
import 'package:nexora/screens/businessAndCompany/utils/employee_id_settings_utils.dart';

void main() {
  group('utils', () {
    test('reads the companies and the three choice maps in order', () {
      final utils = EmployeeIdSettingsUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'Tanvir', 'short_name': 'TCL'},
          {'id': 0, 'name': 'Broken'},
        ],
        'id_format': {
          '{id_number}': 'Number Only',
          '{company_prefix}{id_number}': 'Company + Number',
        },
        'padding_type': {'0': 'Zero Padding', 'none': 'No Padding'},
        'case_format': [
          {'value': 'upper', 'label': 'UPPERCASE'},
          {'label': 'no value'},
        ],
      });

      expect(utils.companies.map((c) => c.id), [1]);
      expect(utils.companies.single.shortName, 'TCL');
      expect(utils.idFormats.map((c) => c.label), [
        'Number Only',
        'Company + Number',
      ]);
      expect(utils.paddingTypes.map((c) => c.value), ['0', 'none']);
      expect(utils.caseFormats.map((c) => c.value), ['upper']);
    });

    test('a bare response is empty, not an error', () {
      final utils = EmployeeIdSettingsUtilsResponse.fromJson({});
      expect(utils.companies, isEmpty);
      expect(utils.idFormats, isEmpty);
    });

    test('scope options read only the lists that were asked for', () {
      final onlyLocations = EmployeeIdScopeOptions.fromJson({
        'locations': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 3, 'name': 'Head Office', 'location_code': 'HQ-1'},
          ],
        },
      });
      expect(
        onlyLocations.locations!.results.single.label,
        'Head Office [HQ-1]',
      );
      expect(onlyLocations.departments, isNull);
    });

    test('a department label carries its code and location', () {
      final department = EmployeeIdDepartmentOption.fromJson({
        'id': '11',
        'name': 'Store',
        'department_code': 'D-11',
        'location__name': 'Ashulia',
      });
      expect(department.id, 11);
      expect(department.label, 'Store [D-11] · Ashulia');
    });
  });

  group('settings', () {
    final json = {
      'id': 5,
      'company': 1,
      'company_name': 'Tanvir Constructions',
      'company_prefix': 'TCL',
      'use_company_prefix': true,
      'use_location_prefix': true,
      'use_department_prefix': false,
      'id_format': '{company_prefix}{location_prefix}{id_number}',
      'id_format_display': 'Company + Location + Number',
      'id_length': 4,
      'padding_type': '0',
      'padding_type_display': 'Zero Padding (001, 002, 003)',
      'starting_number': '7',
      'separator': '',
      'case_format': 'upper',
      'case_format_display': 'UPPERCASE',
      'analyze_existing_ids': true,
      'allow_duplicates': false,
      'is_active': true,
      'sample_preview': 'TCL1010007',
      'created_at': '2025-03-14T10:30:00Z',
    };

    test('a list row reads every field and the derived labels', () {
      final item = EmployeeIdSettingsListItem.fromJson(json);

      expect(item.companyId, 1);
      expect(item.startingNumber, 7);
      expect(item.enabledPrefixes, ['Company', 'Location']);
      expect(item.caseLabel, 'UPPERCASE');
      expect(item.formatLabel, 'Company + Location + Number');
      expect(item.paddingShortLabel, 'Zero Padding');
      expect(item.statusLabel, 'Active');
      expect(item.createdAt, isNotNull);
    });

    test('missing fields fall back to the model defaults', () {
      final item = EmployeeIdSettingsListItem.fromJson({'id': 1});

      expect(item.idLength, 4);
      expect(item.paddingType, '0');
      expect(item.startingNumber, 1);
      expect(item.caseFormat, 'upper');
      expect(item.useCompanyPrefix, isTrue);
      expect(item.useDepartmentPrefix, isFalse);
      expect(item.isActive, isTrue);
      expect(item.caseLabel, 'upper');
    });

    test('no prefixes at all is called out', () {
      final item = EmployeeIdSettingsListItem.fromJson({
        ...json,
        'use_company_prefix': false,
        'use_location_prefix': false,
      });
      expect(item.enabledPrefixes, isEmpty);
      expect(item.paddingShortLabel, 'Zero Padding');
    });

    test('details add the counts and the per-location samples', () {
      final detail = EmployeeIdSettingsDetailModel.fromJson({
        ...json,
        'locations_count': 3,
        'departments_count': 7,
        'combinations_preview': [
          {
            'location_id': 3,
            'location_name': 'Head Office',
            'location_prefix': '101',
            'preview_id': 'TCL1010007',
            'next_number': 7,
          },
          'junk',
        ],
      });

      expect(detail.idFormat, json['id_format']);
      expect(detail.locationsCount, 3);
      expect(detail.departmentsCount, 7);
      expect(detail.combinationsPreview.single.nextNumber, 7);
    });

    test('the form sends every field under the API names', () {
      const data = EmployeeIdSettingsFormData(
        companyId: 1,
        useCompanyPrefix: true,
        useLocationPrefix: false,
        useDepartmentPrefix: true,
        idFormat: '{company_prefix}{department_prefix}{id_number}',
        idLength: 5,
        paddingType: 'none',
        startingNumber: 10,
        separator: '-',
        caseFormat: 'title',
      );

      expect(data.toJson(), {
        'company': 1,
        'use_company_prefix': true,
        'use_location_prefix': false,
        'use_department_prefix': true,
        'id_format': '{company_prefix}{department_prefix}{id_number}',
        'id_length': 5,
        'padding_type': 'none',
        'starting_number': 10,
        'separator': '-',
        'case_format': 'title',
        'analyze_existing_ids': true,
        'allow_duplicates': false,
        'is_active': true,
      });
    });
  });

  group('tool results', () {
    test('a preview reads the prefixes and the analysis it nests', () {
      final result = EmployeeIdPreviewResult.fromJson({
        'preview_id': 'TCL1010007',
        'next_number': 7,
        'company': 'Tanvir',
        'location': 'Head Office',
        'department': null,
        'prefixes': {'company': 'TCL', 'location': '101', 'department': ''},
        'analysis': {'max_number': 6, 'matching_count': 6},
      });

      expect(result.previewId, 'TCL1010007');
      expect(result.companyPrefix, 'TCL');
      expect(result.locationPrefix, '101');
      expect(result.departmentPrefix, '');
      expect(result.department, isNull);
      expect(result.matchingCount, 6);
      expect(result.highestNumber, 6);
    });

    test('an analysis totals its combinations', () {
      final result = EmployeeIdAnalysisResult.fromJson({
        'company_name': 'Tanvir',
        'analysis_results': [
          {
            'location': 'A',
            'max_number': 12,
            'matching_count': 12,
            'next_number': 13,
          },
          {
            'location': 'B',
            'max_number': 3,
            'matching_count': 2,
            'next_number': 4,
          },
        ],
      });

      expect(result.combinations.length, 2);
      expect(result.totalMatching, 14);
      expect(result.highestNumber, 12);
    });

    test('the next number of one combination honours the starting number', () {
      const low = EmployeeIdSpecificAnalysis(maxNumber: 3);
      expect(low.nextNumber(1), 4);
      expect(low.nextNumber(100), 100);
      expect(const EmployeeIdSpecificAnalysis().nextNumber(1), 1);
    });

    test('a specific analysis reads the nested analysis', () {
      final result = EmployeeIdSpecificAnalysis.fromJson({
        'location': 'Head Office',
        'department': 'Store',
        'analysis': {
          'expected_prefix': 'TCL101',
          'max_number': 12,
          'matching_count': 11,
        },
      });
      expect(result.expectedPrefix, 'TCL101');
      expect(result.department, 'Store');
      expect(result.matchingCount, 11);
    });

    test('a validation counts the locations that failed', () {
      final result = EmployeeIdValidationResult.fromJson({
        'company': 'Tanvir',
        'validation_results': [
          {'location_name': 'A', 'valid': true, 'preview_id': 'X1'},
          {'location_name': 'B', 'valid': false, 'message': 'bad'},
        ],
      });
      expect(result.invalidCount, 1);
      expect(result.rows.last.message, 'bad');
    });
  });

  group('sample ID', () {
    String sample({
      String format = '{company_prefix}{location_prefix}{id_number}',
      bool company = true,
      bool location = true,
      bool department = false,
      int length = 4,
      String padding = '0',
      int start = 1,
      String caseFormat = 'upper',
      String separator = '',
      String companyPrefix = 'Tcl',
    }) => simulateEmployeeId(
      idFormat: format,
      useCompanyPrefix: company,
      useLocationPrefix: location,
      useDepartmentPrefix: department,
      idLength: length,
      paddingType: padding,
      startingNumber: start,
      caseFormat: caseFormat,
      separator: separator,
      companyPrefix: companyPrefix,
    );

    test('fills the template with cased prefixes and a padded number', () {
      expect(sample(), 'TCLLOC0001');
      expect(sample(caseFormat: 'lower'), 'tclloc0001');
      expect(sample(caseFormat: 'original'), 'TclLOC0001');
      expect(sample(caseFormat: 'title'), 'TclLoc0001');
    });

    test('padding none leaves the number bare', () {
      expect(sample(padding: 'none', start: 7, length: 6), 'TCLLOC7');
      expect(sample(start: 7, length: 6), 'TCLLOC000007');
    });

    test('a prefix that is switched off is left out', () {
      expect(
        sample(
          format: '{company_prefix}-{location_prefix}-{id_number}',
          location: false,
        ),
        'TCL--0001',
      );
      expect(
        sample(format: '{id_number}', company: false, location: false),
        '0001',
      );
    });

    test(
      'a separator the template lacks joins the parts, as the server does',
      () {
        expect(sample(separator: '-'), 'TCL-LOC-0001');
        // The server checks the raw template, placeholder names included, and
        // every placeholder contains '_': an '_' separator is never applied.
        expect(sample(separator: '_'), 'TCLLOC0001');
        // Already in the template: the template wins.
        expect(
          sample(
            format: '{company_prefix}-{location_prefix}-{id_number}',
            separator: '-',
          ),
          'TCL-LOC-0001',
        );
      },
    );

    test('title case follows Python: a capital after every non-letter', () {
      expect(applyEmployeeIdCase('ab-cd e1f', 'title'), 'Ab-Cd E1F');
    });
  });

  group('format problems', () {
    List<String> problems(
      String format, {
      bool company = true,
      bool location = true,
      bool department = false,
    }) => idFormatProblems(
      idFormat: format,
      useCompanyPrefix: company,
      useLocationPrefix: location,
      useDepartmentPrefix: department,
    );

    test('a consistent format has none', () {
      expect(problems('{company_prefix}{location_prefix}{id_number}'), isEmpty);
    });

    test('every prefix the template names must be switched on', () {
      expect(problems('{department_prefix}{id_number}'), hasLength(1));
      expect(
        problems(
          '{company_prefix}{location_prefix}{id_number}',
          company: false,
          location: false,
        ),
        hasLength(2),
      );
    });

    test('the template must carry the number', () {
      expect(problems('{company_prefix}'), hasLength(1));
    });
  });
}
