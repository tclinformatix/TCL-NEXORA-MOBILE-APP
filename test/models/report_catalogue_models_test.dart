import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';

void main() {
  group('ReportCatalogueResponse', () {
    test('parses groups, reports, and filter metadata', () {
      final response = ReportCatalogueResponse.fromJson({
        'groups': [
          {
            'key': 'register',
            'label': 'Registers',
            'description': 'Row-per-record reports',
            'icon': 'solar:clipboard-list-broken',
            'reports': [
              {
                'slug': 'leave-register',
                'group': 'register',
                'title': 'Leave Register',
                'subtitle': 'Requests',
                'description': 'Every leave request in the period.',
                'icon': 'solar:clipboard-list-broken',
                'orientation': 'landscape',
                'filters': [
                  {
                    'key': 'leave_policy',
                    'label': 'Leave Type',
                    'type': 'select',
                    'source': 'leave_policies',
                    'placeholder': 'All leave types',
                  },
                  {
                    'key': 'search',
                    'label': 'Employee Search',
                    'type': 'text',
                  },
                ],
              },
            ],
          },
        ],
        'report_count': '1',
      });

      expect(response.reportCount, 1);
      expect(response.groups.single.key, 'register');
      final report = response.groups.single.reports.single;
      expect(report.slug, 'leave-register');
      expect(report.orientation, 'landscape');
      expect(report.hasSearchFilter, isTrue);
      expect(report.filters.first.source, 'leave_policies');
      expect(report.filters.first.placeholder, 'All leave types');
    });

    test('derives count and handles malformed optional collections', () {
      final response = ReportCatalogueResponse.fromJson({
        'groups': [
          {
            'label': 'Position',
            'reports': [
              {'slug': 'leave-balance', 'title': 'Leave Balance'},
              {'slug': 'leave-liability', 'title': 'Leave Liability'},
            ],
          },
          {'label': 'Ignored malformed reports', 'reports': 'not-a-list'},
        ],
      });

      expect(response.reportCount, 2);
      expect(response.groups, hasLength(2));
      expect(response.groups.last.reports, isEmpty);
      expect(response.groups.first.reports.first.orientation, 'portrait');
    });
  });
}
