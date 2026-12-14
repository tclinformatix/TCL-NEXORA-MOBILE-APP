import 'package:material_ui/material_ui.dart';

class PrimaryFeatureModel {
  final String? key;
  final int priority;
  final IconData icon;
  final int? id;
  final String? label;
  final bool? hasPermission;
  final List<SecondaryFeatureModel>? children;

  PrimaryFeatureModel({
    required this.key,
    required this.priority,
    required this.icon,
    required this.id,
    required this.label,
    required this.hasPermission,
    required this.children,
  });



  factory PrimaryFeatureModel.fromJsonWithKey(String key, Map<String, dynamic> json) {
    List<SecondaryFeatureModel> children = [];
    if (json['children'] != null && json['children'] is List) {
      children = (json['children'] as List<dynamic>).where((e) {
        return featurePriorities.containsKey(key) &&
            featurePriorities[key]['children'] != null &&
            (featurePriorities[key]['children'] as Map<String, dynamic>).containsKey(e['name']);
      }).map((e) {
        return SecondaryFeatureModel.fromJson(e as Map<String, dynamic>, key);
      }).toList();
      children.sort((a, b) => a.priority.compareTo(b.priority));
    }
    return PrimaryFeatureModel(
      key: key,
      priority: featurePriorities.containsKey(key) ? featurePriorities[key]['priority'] : featurePriorities.keys.length + 1,
      icon: featurePriorities.containsKey(key) ? featurePriorities[key]['icon'] : Icons.grid_view_outlined,
      id: json['id'] as int?,
      label: _featureLabel(featurePriorities[key], json['label']),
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
  final String? route;

  SecondaryFeatureModel({
    required this.id,
    required this.priority,
    required this.name,
    required this.hasPermission,
    required this.label,
    this.route,
  });

  factory SecondaryFeatureModel.fromJson(Map<String, dynamic> json, String groupKey) {
    bool groupKeyExist = featurePriorities.containsKey(groupKey)
        && featurePriorities[groupKey]['children'] != null
        && (featurePriorities[groupKey]['children'] as Map<String, dynamic>).isNotEmpty;

    bool featureExist = groupKeyExist && (featurePriorities[groupKey]['children'] as Map<String, dynamic>).containsKey(json['name']);

    int priority = groupKeyExist ? featureExist
          ? (featurePriorities[groupKey]['children'] as Map<String, dynamic>)[json['name']]['priority'] as int
          : featurePriorities[groupKey]['children'].keys.length + 1
      : 1;

    return SecondaryFeatureModel(
      id: json['id'] as int?,
      priority: priority,
      name: json['name'] as String?,
      hasPermission: json['has_permission'] as bool?,
      label: _featureLabel(
        featureExist ? featurePriorities[groupKey]['children'][json['name']] : null,
        json['label'],
      ),
    );
  }
}

/// The name a group or feature is shown under: the server's, unless its
/// [featurePriorities] entry says `'useLocalLabel': true`. The entry's label
/// also stands in when the server sends none.
String? _featureLabel(Map<String, dynamic>? entry, Object? serverLabel) {
  final local = entry?['label'] as String?;
  final server = serverLabel as String?;
  if (entry?['useLocalLabel'] == true) return local ?? server;
  return server == null || server.isEmpty ? local : server;
}

/// The groups and features the sidebar shows, in `priority` order. Add
/// `'useLocalLabel': true` to an entry (group or feature) to show its `label`
/// here instead of the one the server returns.
const Map<String, dynamic> featurePriorities = {
  'dashboards': {
    'priority': 1,
    'icon': Icons.speed_rounded,
    'label': 'Dashboards',
    'children': {
      'analytics': {
        'priority': 1,
        'label': 'Employee Workspace',
        'useLocalLabel': true,
      },
      // 'my-attendance-report': {
      //   'priority': 2,
      //   'label': 'My Attendance Report',
      // },
      // 'hr-dashboard': {
      //   'priority': 3,
      //   'label': 'HR Dashboard',
      // },
      'approval-reports': {
        'priority': 4,
        'label': 'Approval Reports',
      },
    },
  },
  'business-company': {
    'priority': 2,
    'icon': Icons.apartment_outlined,
    'label': 'Business & Company',
    'children': {
      'industry': {
        'priority': 1,
        'label': 'Industry',
      },
      'company-group': {
        'priority': 2,
        'label': 'Company Group',
      },
      'company': {
        'priority': 3,
        'label': 'Company',
      },
      'company-location': {
        'priority': 4,
        'label': 'Company Location',
      },
      'company-department-type': {
        'priority': 5,
        'label': 'Company Department Type',
      },
      'company-department': {
        'priority': 6,
        'label': 'Company Department',
      },
      'designation': {
        'priority': 7,
        'label': 'Designation',
      },
      'employee-id-settings': {
        'priority': 8,
        'label': 'Employee ID Settings',
      },
      'company-relationship': {
        'priority': 9,
        'label': 'Company Relationship',
      },
    },
  },
  // 'core-hr': {
  //   'priority': 3,
  //   'icon': Icons.badge_outlined,
  //   'label': 'Core HR',
  //   'children': {
  //     'generate-documents': {
  //       'priority': 1,
  //       'label': 'Generate Documents',
  //     },
  //   },
  // },
  'employees': {
    'priority': 4,
    'icon': Icons.groups_rounded,
    'label': 'Employees',
    'children': {
      // The server's feature key is `employee` (the web menu's key), labelled
      // "Employee"; the web shows it as "Employee List". `employee-list` is
      // kept for older servers.
      'employee': {
        'priority': 1,
        'label': 'Employee List',
        'useLocalLabel': true,
      },
      'employee-list': {
        'priority': 1,
        'label': 'Employee List',
      },
      'add-employee': {
        'priority': 2,
        'label': 'Add Employee',
      },
      'employee-salary-structures': {
        'priority': 3,
        'label': 'Employee Salary Structures',
      },
      'employee-hierarchy': {
        'priority': 4,
        'label': 'Employee Hierarchy',
      },
      'employee-reports': {
        'priority': 5,
        'label': 'Employee Reports',
      },
      'employee-working-location-transfer-management': {
        'priority': 6,
        'label': 'Employee Working Location Transfer Management',
      },
      'employee-working-location-transfer-request': {
        'priority': 7,
        'label': 'My Working Location Transfer Requests',
      },
      // 'employee-benefits': {
      //   'priority': 8,
      //   'label': 'Employee Benefits',
      // },
      'employee-allowances': {
        'priority': 9,
        'label': 'Employee Benefits',
      },
      'employee-deductions': {
        'priority': 10,
        'label': 'Employee Deductions',
      },
      // 'company-termination': {
      //   'priority': 3,
      //   'label': 'Company Termination',
      // },
      // 'employee-resignation': {
      //   'priority': 4,
      //   'label': 'My Resignation Requests',
      // },
      // 'termination-approval': {
      //   'priority': 5,
      //   'label': 'Termination Approval',
      // },
      // 'termination-signatory': {
      //   'priority': 6,
      //   'label': 'Termination Signatory',
      // },
      // 'employee-loans': {
      //   'priority': 9,
      //   'label': 'Employee Loans',
      // },
      // 'my-loan-requests': {
      //   'priority': 10,
      //   'label': 'Employee Loan Requests',
      // },
      // 'employee-salary-management': {
      //   'priority': 11,
      //   'label': 'Employee Salary Management',
      // },
      // 'employee-investment': {
      //   'priority': 13,
      //   'label': 'Employee Investment',
      // },
      // 'employee-working-location-transfer': {
      //   'priority': 15,
      //   'label': 'Location Transfer Request',
      // },
      // 'employee-working-location-transfer-approval': {
      //   'priority': 16,
      //   'label': 'Location Transfer Approval',
      // },
      // 'employee-working-location-transfer-signatory': {
      //   'priority': 17,
      //   'label': 'Location Transfer Signatory',
      // },
    },
  },
  'attendance': {
    'priority': 5,
    'icon': Icons.access_time_rounded,
    'label': 'Attendance',
    'children': {
      'attendance-settings': {
        'priority': 1,
        'label': 'Attendance Settings',
      },
      'workshifts': {
        'priority': 2,
        'label': 'Workshifts',
      },
      'record-attendance': {
        'priority': 3,
        'label': 'Attendance Records',
      },
      'manual-attendance': {
        'priority': 4,
        'label': 'Manual Attendance',
      },
      'attendance-regularization': {
        'priority': 5,
        'label': 'Employee Regularization',
      },
      'attendance-regularization-request': {
        'priority': 6,
        'label': 'My Regularization Request',
      },
      'overtime': {
        'priority': 7,
        'label': 'Overtime',
      },
      'holiday': {
        'priority': 8,
        'label': 'Holiday',
      },
      'attendance-reports': {
        'priority': 9,
        'label': 'Attendance Reports',
      },
    },
  },
  'leave-management': {
    'priority': 6,
    'icon': Icons.event_available_outlined,
    'label': 'Leave Management',
    'children': {
      'employee-leave-management': {
        'priority': 1,
        'label': 'Employee Leave Management',
      },
      'leave-policy': {
        'priority': 2,
        'label': 'Leave Policies',
      },
      'leave-balance': {
        'priority': 3,
        'label': 'Leave Balances',
      },
      'signatory-layers': {
        'priority': 4,
        'label': 'Signatory Layers',
      },
      'my-leave-requests': {
        'priority': 5,
        'label': 'My Leave Requests',
      },
      // 'my-encashment-requests': {
      //   'priority': 6,
      //   'label': 'My Encashment Requests'
      // },
      'employee-encashment': {
        'priority': 6,
        'label': 'My Encashment Requests',
      },
      'hr-encashment': {
        'priority': 7,
        'label': 'Employee Encashment Management',
      },
      'leave-reports': {
        'priority': 10,
        'label': 'Leave Reports',
      },
      // 'employee-leave': {
      //   'priority': 2,
      //   'label': 'Employee Leave',
      // },
      // 'leave-approval': {
      //   'priority': 7,
      //   'label': 'Leave Approval',
      // },
    }
  },
  'offboarding': {
    'priority': 7,
    'icon': Icons.person_remove_alt_1_outlined,
    'label': 'Employee Offboarding',
    'children': {
      'employee-resignation-management': {
        'priority': 1,
        'label': 'Employee Resignation Management',
      },
      'employee-resignation-request': {
        'priority': 2,
        'label': 'My Resignation Requests',
      },
      'company-resignation-policy-settings': {
        'priority': 3,
        'label': 'Resignation Policy',
      },
      'company-termination-policy-settings': {
        'priority': 4,
        'label': 'Termination Policy',
      },
      'employee-termination-management': {
        'priority': 5,
        'label': 'Employee Termination Management',
      },
    },
  },
  'mess-fooding': {
    'priority': 8,
    'icon': Icons.restaurant_menu_rounded,
    'label': 'Mess Fooding',
    'children': {
      'mess-fooding-config': {
        'priority': 1,
        'label': 'Mess Fooding Config',
      },
      'mess-fooding-management': {
        'priority': 2,
        'label': 'Mess Fooding Management',
      },
    },
  },
  'payroll': {
    'priority': 9,
    'icon': Icons.payment_rounded,
    'label': 'Payroll',
    'children': {
      'payroll-settings': {
        'priority': 1,
        'label': 'Payroll Settings',
      },
      'pay-period': {
        'priority': 2,
        'label': 'Pay Period',
      },
      'payroll-group': {
        'priority': 3,
        'label': 'Payroll Groups',
      },
      'payroll-run-management': {
        'priority': 4,
        'label': 'Payroll Run Management',
      },
      'payroll-disbursement': {
        'priority': 5,
        'label': 'Payroll Disbursement',
      },
      'payroll-record-management': {
        'priority': 6,
        'label': 'Payroll Record Management',
      },
      'bank-advice': {
        'priority': 7,
        'label': 'Bank Advice',
      },
      'payroll-reports': {
        'priority': 8,
        'label': 'Payroll Reports',
      },
      'tax-management': {
        'priority': 9,
        'label': 'Tax Management',
      },

      // 'payment-method-management': {
      //   'priority': 2,
      //   'label': 'Payment Method Management',
      // },
      // 'payroll-approval': {
      //   'priority': 3,
      //   'label': 'Payroll Approval',
      // },
      // 'payroll-signatory': {
      //   'priority': 7,
      //   'label': 'Payroll Signatory',
      // },
      // 'tax-brackets': {
      //   'priority': 8,
      //   'label': 'Tax Brackets',
      // },
    },
  },
  'salary': {
    'priority': 10,
    'icon': Icons.payments_outlined,
    'label': 'Salary',
    'children': {
      'salary-grade': {
        'priority': 1,
        'label': 'Salary Grades',
      },
      'salary-structures': {
        'priority': 2,
        'label': 'Salary Structures',
      },
      'salary-allowance-type': {
        'priority': 3,
        'label': 'Salary Allowance Type',
      },
      'salary-deduction-type': {
        'priority': 4,
        'label': 'Salary Deduction Type',
      },
      'bonus-types': {
        'priority': 5,
        'label': 'Bonus Types',
      },
      'bonus-records': {
        'priority': 6,
        'label': 'Bonus Records',
      },

      // 'salary-advance-management': {
      //   'priority': 3,
      //   'label': 'Salary Advance Management',
      // },
      // 'salary-allowance-deduction': {
      //   'priority': 4,
      //   'label': 'Salary Allowance Deduction',
      // },
    },
  },
  'salary-appraisal': {
    'priority': 11,
    'icon': Icons.money,
    'label': 'Promotion and Appraisal',
    'children': {
      'company-salary-appraisal-settings': {
        'priority': 1,
        'label': 'Company Salary Appraisal Settings',
      },
      'employee-salary-increment-request': {
        'priority': 2,
        'label': 'Employee Salary Increment Request',
      },
      'employee-salary-increment-management': {
        'priority': 3,
        'label': 'Employee Salary Increment Management',
      },
      'hr-salary-appraisal': {
        'priority': 4,
        'label': 'Employee Promotion and Appraisals',
      },
      'auto-created-appraisals': {
        'priority': 5,
        'label': 'Automated Salary Appraisals',
      },
      // 'salary-increment-approval': {
      //   'priority': 6,
      //   'label': 'Salary Increment Approval',
      // },
      // 'salary-increment-signatory-layer': {
      //   'priority': 7,
      //   'label': 'Salary Increment Signatory Layer',
      // },
    },
  },
  'investment-management': {
    'priority': 12,
    'icon': Icons.trending_up_rounded,
    'label': 'Investment Management',
    'children': {
      'employee-investment-management': {
        'priority': 1,
        'label': 'Employee Investment Management',
      },
      'employee-investment-request': {
        'priority': 2,
        'label': 'My Investment Requests',
      },
      // 'investment-approval': {
      //   'priority': 3,
      //   'label': 'Investment Approval'
      // },
      // 'investment-signatory': {
      //   'priority': 4,
      //   'label': 'Investment Signatory'
      // },
    },
  },
  'loan': {
    'priority': 13,
    'icon': Icons.handshake_outlined,
    'label': 'Loan',
    'children': {
      'loan-management': {
        'priority': 1,
        'label': 'Loan Management',
      },
      'loan-repayments': {
        'priority': 2,
        'label': 'Loan Repayments',
      },
      'loan-types': {
        'priority': 3,
        'label': 'Loan Types',
      },
      'loan-calculator': {
        'priority': 4,
        'label': 'Loan Calculator',
      },
      'my-loans': {
        'priority': 5,
        'label': 'My Loans',
      },
      'loan-reports': {
        'priority': 6,
        'label': 'Loan Reports',
      },
      'loan-settings': {
        'priority': 7,
        'label': 'Loan Settings',
      },
    },
  },
  'salary-advance': {
    'priority': 14,
    'icon': Icons.attach_money_rounded,
    'label': 'Salary Advance',
    'children': {
      'salary-advance-management': {
        'priority': 1,
        'label': 'Salary Advance Management',
      },
      'my-advances': {
        'priority': 2,
        'label': 'My Advances',
      },
      'salary-advance-reports': {
        'priority': 3,
        'label': 'Salary Advance Reports',
      },
      'salary-advance-settings': {
        'priority': 4,
        'label': 'Salary Advance Settings',
      },
      'payroll-payment-collection-settings': {
        'priority': 5,
        'label': 'Early Payout Settings',
      },
      'my-payroll-payment-collection': {
        'priority': 6,
        'label': 'My Early Payouts',
      },
      'employee-payroll-payment-collection-request': {
        'priority': 7,
        'label': 'Employee Early Payouts',
      },
      'emergency-advance-payout': {
        'priority': 8,
        'label': 'Emergency Advance & Early Payouts',
      },
    },
  },
  // 'accounting': {
  //   'priority': 15,
  //   'icon': Icons.account_balance_wallet_outlined,
  //   'label': 'Accounting',
  //   'children': {
  //     'accounting-configuration': {
  //       'priority': 1,
  //       'label': 'Accounting Configuration'
  //     },
  //     'chart-of-accounts': {
  //       'priority': 2,
  //       'label': 'Chart of Accounts'
  //     },
  //     'voucher-type-management': {
  //       'priority': 3,
  //       'label': 'Voucher Types'
  //     },
  //     'voucher-management': {
  //       'priority': 4,
  //       'label': 'Voucher Management'
  //     },
  //   }
  // },
  // 'project-management': {
  //   'priority': 16,
  //   'icon': Icons.maps_home_work_outlined,
  //   'label': 'Project Management',
  //   'children': {
  //     'project-types': {
  //       'priority': 1,
  //       'label': 'Project Types',
  //     },
  //     'project': {
  //       'priority': 2,
  //       'label': 'Project',
  //     },
  //     'boq-management': {
  //       'priority': 3,
  //       'label': 'BOQ Management',
  //     },
  //     'boq-items': {
  //       'priority': 4,
  //       'label': 'BOQ Items',
  //     },
  //     'budget-management': {
  //       'priority': 5,
  //       'label': 'Budget Management',
  //     },
  //     'budget-items': {
  //       'priority': 6,
  //       'label': 'Budget Items',
  //     },
  //   },
  // },
  // 'requisition-management': {
  //   'priority': 17,
  //   'icon': Icons.request_page_outlined,
  //   'label': 'Requisition Management',
  //   'children': {
  //     'requisition-list': {
  //       'priority': 1,
  //       'label': 'Requisition List',
  //     },
  //     'approved-requisitions': {
  //       'priority': 2,
  //       'label': 'Approved Requisitions',
  //     },
  //     'requisition-summarizer': {
  //       'priority': 3,
  //       'label': 'Requisition Summarizer',
  //     },
  //   },
  // },
  // 'asset-management': {
  //   'priority': 18,
  //   'icon': Icons.inventory_2_outlined,
  //   'label': 'Asset Management',
  //   'children': {
  //     'asset-category': {
  //       'priority': 1,
  //       'label': 'Asset Category',
  //     },
  //     'asset-sub-category': {
  //       'priority': 2,
  //       'label': 'Asset Sub Category',
  //     },
  //     'asset': {
  //       'priority': 3,
  //       'label': 'Assets',
  //     },
  //     'asset-meter-reading': {
  //       'priority': 4,
  //       'label': 'Asset Meter Readings',
  //     },
  //     'asset-fuel-log': {
  //       'priority': 5,
  //       'label': 'Asset Fuel Logs',
  //     },
  //     'asset-work-log': {
  //       'priority': 6,
  //       'label': 'Asset Work Logs',
  //     },
  //     'asset-maintenance-plan': {
  //       'priority': 7,
  //       'label': 'Asset Maintenance Plans',
  //     },
  //   },
  // },
  // 'erp-signatory': {
  //   'priority': 19,
  //   'icon': Icons.admin_panel_settings_outlined,
  //   'label': 'ERP Signatory',
  //   'children': {
  //     'erp-signatory-engine': {
  //       'priority': 1,
  //       'label': 'Engine',
  //     },
  //     'erp-signatory-layers': {
  //       'priority': 2,
  //       'label': 'Layers',
  //     },
  //   },
  // },
  'permissions': {
    'priority': 20,
    'icon': Icons.lock_outline_rounded,
    'label': 'Permissions',
    'children': {
      'role-management': {
        'priority': 1,
        'label': 'Role Management',
      },
      'employee-permissions': {
        'priority': 2,
        'label': 'Employee Permissions',
      },
      'default-permissions': {
        'priority': 3,
        'label': 'Default Permissions',
      },
      // 'employee-role-assign': {
      //   'priority': 2,
      //   'label': 'Employee Role Assign',
      // },
      // 'role-permissions': {
      //   'priority': 4,
      //   'label': 'Role Permissions',
      // },
    },
  },
};