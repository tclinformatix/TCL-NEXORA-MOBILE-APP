class PrimaryFeatureModel {
  final String? key;
  final int priority;
  final int? id;
  final String? label;
  final bool? hasPermission;
  final List<SecondaryFeatureModel>? children;

  PrimaryFeatureModel({
    required this.key,
    required this.priority,
    required this.id,
    required this.label,
    required this.hasPermission,
    required this.children,
  });



  factory PrimaryFeatureModel.fromJsonWithKey(String key, Map<String, dynamic> json) {
    List<SecondaryFeatureModel> children = [];
    if (json['children'] != null && json['children'] is List) {
      children = (json['children'] as List<dynamic>).map((e) {
        return SecondaryFeatureModel.fromJson(e as Map<String, dynamic>, key);
      }).toList();
      children.sort((a, b) => a.priority.compareTo(b.priority));
    }
    return PrimaryFeatureModel(
      key: key,
      priority: featurePriorities.containsKey(key) ? featurePriorities[key]['priority'] : featurePriorities.keys.length + 1,
      id: json['id'] as int?,
      label: json['label'] as String?,
      hasPermission: json['has_permission'] as bool?,
      children: children,
    );
  }
}

class SecondaryFeatureModel {
  final int? id;
  final int priority;
  final String? name;
  final bool? hasPermission;
  final String? label;

  SecondaryFeatureModel({
    required this.id,
    required this.priority,
    required this.name,
    required this.hasPermission,
    required this.label,
  });

  factory SecondaryFeatureModel.fromJson(Map<String, dynamic> json, String groupKey) {
    bool groupKeyExist = featurePriorities.containsKey(groupKey)
        && featurePriorities[groupKey]['children'] != null
        && (featurePriorities[groupKey]['children'] as Map<String, int>).isNotEmpty;

    bool featureExist = groupKeyExist && (featurePriorities[groupKey]['children'] as Map<String, int>).containsKey(json['name']);

    int priority = groupKeyExist ? featureExist
          ? (featurePriorities[groupKey]['children'] as Map<String, int>)[json['name']]
          : featurePriorities[groupKey]['children'].keys.length + 1
      : 1;

    return SecondaryFeatureModel(
      id: json['id'] as int?,
      priority: priority,
      name: json['name'] as String?,
      hasPermission: json['has_permission'] as bool?,
      label: json['label'] as String?,
    );
  }
}

const Map<String, dynamic> featurePriorities = {
  'dashboards': {
    'priority': 1,
    'children': {
      'analytics': 1,
      'my-attendance-report': 2,
      'hr-dashboard': 3,
    },
  },
  'business-company': {
    'priority': 2,
    'children': {
      'industry': 1,
      'company-group': 2,
      'company': 3,
      'company-location': 4,
      'company-department-type': 5,
      'company-department': 6,
      'designation': 7,
      'employee-id-settings': 8,
      'company-relationship': 9,
    },
  },
  'core-hr': {
    'priority': 3,
    'children': {
      'generate-documents': 1,
    },
  },
  'employees': {
    'priority': 4,
    'children': {
      'employee-list': 1,
      'add-employee': 2,
      'company-termination': 3,
      'employee-resignation': 4,
      'termination-approval': 5,
      'termination-signatory': 6,
      'employee-allowances': 7,
      'employee-deductions': 8,
      'employee-loans': 9,
      'my-loan-requests': 10,
      'employee-salary-management': 11,
      'employee-salary-structures': 12,
      'employee-investment': 13,
      'employee-hierarchy': 14,
      'employee-working-location-transfer': 15,
      'employee-working-location-transfer-approval': 16,
      'employee-working-location-transfer-signatory': 17,
    },
  },
  'attendance': {
    'priority': 5,
    'children': {
      'attendance-settings': 1,
      'workshifts': 2,
      'record-attendance': 3,
      'manual-attendance': 4,
      'attendance-regularization-request': 5,
      'overtime-types': 6,
      'overtime-records': 7,
      'holiday': 8,
      'employee-specific-holidays': 9,
    },
  },
  'leave-management': {
    'priority': 6,
    'children': {
      'employee-encashment': 1,
      'employee-leave': 2,
      'encashment-approval': 3,
      'encashment-signatory-layers': 4,
      'hr-encashment': 5,
      'hr-leave-requests': 6,
      'leave-approval': 7,
      'leave-balance': 8,
      'leave-policy': 9,
      'leave-reports': 10,
      'signatory-layers': 11,
    },
  },
  'payroll': {
    'priority': 7,
    'children': {
      'pay-period': 1,
      'payment-method-management': 2,
      'payroll-approval': 3,
      'payroll-record-management': 4,
      'payroll-run-management': 5,
      'payroll-settings': 6,
      'payroll-signatory': 7,
      'tax-brackets': 8,
      'tax-management': 9,
    },
  },
  'salary': {
    'priority': 8,
    'children': {
      'bonus-records': 1,
      'bonus-types': 2,
      'salary-advance-management': 3,
      'salary-allowance-deduction': 4,
      'salary-allowance-type': 5,
      'salary-deduction-type': 6,
      'salary-grades': 7,
      'salary-structures': 8,
    },
  },
  'salary-appraisal': {
    'priority': 9,
    'children': {
      'auto-created-appraisals': 1,
      'company-salary-appraisal-settings': 2,
      'employee-salary-increment-request': 3,
      'hr-salary-appraisal': 4,
      'salary-increment-approval': 5,
      'salary-increment-signatory-layer': 6,
    },
  },
  'salary-advance': {
    'priority': 10,
    'children': {
      'salary-advance-settings': 1,
      'salary-advance-signatory-layer': 2,
      'salary-advance-approval': 3,
      'salary-advance-management': 4,
    },
  },
  'investment': {
    'priority': 11,
    'children': {
      'investment-approval': 1,
      'investment-signatory': 2,
    },
  },
  'loan': {
    'priority': 12,
    'children': {
      'loan-analytics': 1,
      'loan-calculator': 2,
      'loan-repayments': 3,
      'loan-reports': 4,
      'loan-types': 5,
    },
  },
  'permissions': {
    'priority': 13,
    'children': {
      'employee-permissions': 1,
      'employee-role-assign': 2,
      'role-management': 3,
      'role-permissions': 4,
    },
  },
};