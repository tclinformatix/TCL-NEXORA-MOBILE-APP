import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/signatory_details_model.dart';

/// One entry of ERP's signatory strip, as ERP (and HRM, which relays it) sends it.
Map<String, dynamic> _entryJson({
  int pk = 1600,
  String status = 'Pending',
  bool canApprove = false,
  bool canReject = false,
  bool canOverrideApprove = false,
  bool canOverrideReject = false,
  Object? comments = '',
  Object? actionBy = const <String, dynamic>{},
  Object? extra,
}) => {
  'pk': pk,
  'layer_final_status': 'Pending',
  'sequence_no': 1,
  'status': status,
  'role': 'Signatory',
  'can_approve': canApprove,
  'can_reject': canReject,
  'can_override_approve': canOverrideApprove,
  'can_override_reject': canOverrideReject,
  // ERP's own spelling.
  'sequence_approver_informtion': {
    'id': 'TCL10126',
    'full_name': 'Syed Saurav Anwar Niloy',
    'department_name': 'IT',
    'designation_title': 'Junior Software Engineer',
    'comments': comments,
    'layer_status': status,
  },
  'action_by_information': actionBy,
  'action_at': null,
  'extra_informations':
      extra ??
      {
        'original_approver_employee_id': 'TCL10126',
        'original_approver_name': 'Syed Saurav Anwar Niloy',
        'original_approver_company': 'Tanvir Constructions Limited',
        'original_action_by_employee_id': null,
        'original_action_by_name': null,
      },
};

/// A leave request's `approvals`, as the approver sees it.
List<Map<String, dynamic>> _leaveApprovals({bool withFlags = true}) => [
  {
    'layer_type': 'Line Manager',
    'layer_number': 1,
    'layer_name': 'Line Manager Approval',
    'all_signatories': [
      {
        'approval_id': 10721,
        'employee_id': 'TCL10002',
        'employee_name': 'Md. Masudur Rahman',
        'designation': 'Director',
        'status': 'Approved',
        'comments': 'Auto-approved',
        'action_date': '2026-09-24T12:40:00+06:00',
        'is_auto_approved': true,
        'is_auto_rejected': false,
        if (withFlags) ...{
          'can_approve': false,
          'can_reject': false,
          'can_override_approve': false,
          'can_override_reject': false,
        },
      },
    ],
    'total_signatories': 1,
    'layer_status': 'Approved',
    'department': 'IT',
    'location': 'Head Office',
  },
  {
    'layer_type': 'Signatory',
    'layer_number': 2,
    'layer_name': 'Signatory Layer 2',
    'all_signatories': [
      {
        'approval_id': 10723,
        'employee_id': 'TCL99999',
        'employee_name': 'TCL Informatix Ltd Admin',
        'designation': null,
        'status': 'Pending',
        'comments': null,
        'action_date': null,
        'is_auto_approved': false,
        'is_auto_rejected': false,
        if (withFlags) ...{
          'can_approve': true,
          'can_reject': true,
          'can_override_approve': false,
          'can_override_reject': false,
        },
      },
    ],
    'total_signatories': 1,
    'layer_status': 'Pending',
    'department': null,
    'location': 'All Locations',
  },
];

void main() {
  group('SignatoryDetailModel.fromJson', () {
    test('reads the entry, its action flags and the approver', () {
      final entry = SignatoryDetailModel.fromJson(
        _entryJson(canApprove: true, canOverrideReject: true),
      );

      expect(entry.pk, 1600);
      expect(entry.status, 'Pending');
      expect(entry.canApprove, isTrue);
      expect(entry.canReject, isFalse);
      expect(entry.canOverrideApprove, isFalse);
      expect(entry.canOverrideReject, isTrue);
      expect(entry.sequenceApproverInformation.id, 'TCL10126');
      expect(entry.sequenceApproverInformation.fullName, contains('Niloy'));
      expect(entry.layerName, isNull);
    });

    test('accepts the correctly spelled approver key as well as ERP\'s', () {
      final json = _entryJson()
        ..['sequence_approver_information'] = {
          'id': 'TCL1',
          'full_name': 'Corrected Key',
          'comments': '',
          'layer_status': 'Pending',
        }
        ..remove('sequence_approver_informtion');

      expect(
        SignatoryDetailModel.fromJson(json).sequenceApproverInformation.id,
        'TCL1',
      );
    });

    test('survives what HRM relays for a task nobody has acted on - null '
        'comments, no actor, no extra information', () {
      final entry = SignatoryDetailModel.fromJson(
        _entryJson(comments: null, actionBy: <String, dynamic>{})
          ..['extra_informations'] = null
          ..['action_at'] = null,
      );

      expect(entry.sequenceApproverInformation.comments, '');
      expect(entry.actionByInformation.fullName, isNull);
      expect(entry.extraInformation.originalApproverCompany, '');
      expect(entry.actionAt, 'N/A');
    });

    test('a flag that is missing is a flag that is off', () {
      final json = _entryJson()
        ..remove('can_approve')
        ..remove('can_override_reject');

      final entry = SignatoryDetailModel.fromJson(json);

      expect(entry.canApprove, isFalse);
      expect(entry.canOverrideReject, isFalse);
    });
  });

  group('HrmSignatoryDetails.fromJson', () {
    test('reads the layer map and the task HRM names for overrides', () {
      final details = HrmSignatoryDetails.fromJson({
        'success': true,
        'overall_status': 'Pending',
        'task_type': 'salary_advance',
        'task_content_type_id': 355,
        'task_object_id': '105',
        'data': {
          '1': [_entryJson(pk: 1600)],
          '2': [_entryJson(pk: 1601), _entryJson(pk: 1602)],
        },
      });

      expect(details.overallStatus, 'Pending');
      expect(details.taskType, 'salary_advance');
      expect(details.taskContentTypeId, 355);
      expect(details.taskObjectId, '105');
      expect(details.layers.keys, [1, 2]);
      expect(details.layers[2]!.map((e) => e.pk), [1601, 1602]);
    });

    test('reads a content-type id that arrives as text', () {
      final details = HrmSignatoryDetails.fromJson({
        'task_content_type_id': '355',
        'data': const {},
      });

      expect(details.taskContentTypeId, 355);
    });

    test('has no content-type id and no layers when HRM sent neither', () {
      final details = HrmSignatoryDetails.fromJson(const {});

      expect(details.taskContentTypeId, isNull);
      expect(details.taskObjectId, '');
      expect(details.layers, isEmpty);
    });

    test('ignores layer keys that are not numbers', () {
      final details = HrmSignatoryDetails.fromJson({
        'data': {
          'first': [_entryJson()],
          '1': [_entryJson()],
        },
      });

      expect(details.layers.keys, [1]);
    });
  });

  group('SignatoryDetailModel.leaveLayersFromJson', () {
    test('maps each leave layer and signatory onto the shared entry', () {
      final layers = SignatoryDetailModel.leaveLayersFromJson(
        _leaveApprovals(),
      );

      expect(layers.keys, [1, 2]);

      final manager = layers[1]!.single;
      // The row a decision is made on is the approval, not the leave request.
      expect(manager.pk, 10721);
      expect(manager.layerName, 'Line Manager Approval');
      expect(manager.role, 'Line Manager');
      expect(manager.sequenceNo, 1);
      expect(manager.layerFinalStatus, 'Approved');
      expect(manager.status, 'Approved');
      expect(manager.sequenceApproverInformation.id, 'TCL10002');
      expect(manager.sequenceApproverInformation.fullName, contains('Masudur'));
      expect(manager.sequenceApproverInformation.designationTitle, 'Director');
      expect(manager.sequenceApproverInformation.comments, 'Auto-approved');
      expect(manager.actionAt, isNot('N/A'));

      final admin = layers[2]!.single;
      expect(admin.pk, 10723);
      expect(admin.layerName, 'Signatory Layer 2');
      expect(admin.layerFinalStatus, 'Pending');
      expect(admin.sequenceApproverInformation.designationTitle, isNull);
      expect(admin.sequenceApproverInformation.comments, '');
      expect(admin.actionAt, 'N/A');
    });

    test('carries the approver\'s action flags', () {
      final layers = SignatoryDetailModel.leaveLayersFromJson(
        _leaveApprovals(),
      );

      final pending = layers[2]!.single;
      expect(pending.canApprove, isTrue);
      expect(pending.canReject, isTrue);
      expect(pending.canOverrideApprove, isFalse);
      expect(pending.canOverrideReject, isFalse);
    });

    test('has every flag off on the requester\'s view, which omits them', () {
      final layers = SignatoryDetailModel.leaveLayersFromJson(
        _leaveApprovals(withFlags: false),
      );

      for (final entry in layers.values.expand((entries) => entries)) {
        expect(entry.canApprove, isFalse);
        expect(entry.canReject, isFalse);
        expect(entry.canOverrideApprove, isFalse);
        expect(entry.canOverrideReject, isFalse);
      }
    });

    test('skips a layer with nobody in it and tolerates a missing chain', () {
      final layers = SignatoryDetailModel.leaveLayersFromJson([
        {'layer_number': 1, 'layer_name': 'Empty', 'all_signatories': const []},
        ..._leaveApprovals().skip(1),
      ]);

      expect(layers.keys, [2]);
      expect(SignatoryDetailModel.leaveLayersFromJson(null), isEmpty);
      expect(SignatoryDetailModel.leaveLayersFromJson('nope'), isEmpty);
    });
  });

  group('signatoryOverallStatus', () {
    List<SignatoryDetailModel> layer(String status) => [
      SignatoryDetailModel.fromJson(
        _entryJson(status: status)..['layer_final_status'] = status,
      ),
    ];

    test('is what the backend reported, when it reported anything', () {
      expect(
        signatoryOverallStatus({1: layer('Pending')}, reported: 'Approved'),
        'Approved',
      );
    });

    test('is the last layer\'s status without a report', () {
      final layers = {1: layer('Approved'), 2: layer('Rejected')};

      expect(signatoryOverallStatus(layers), 'Rejected');
      expect(signatoryOverallStatus(layers, reported: ''), 'Rejected');
      expect(signatoryOverallStatus(layers, reported: '  '), 'Rejected');
    });

    test('orders layers by number, not by how they were inserted', () {
      final layers = {2: layer('Pending'), 1: layer('Approved')};

      expect(signatoryOverallStatus(layers), 'Pending');
    });

    test('is Pending for a chain with nothing in it', () {
      expect(signatoryOverallStatus(const {}), 'Pending');
    });
  });

  group('SignatoryHistory.tryParse', () {
    Map<String, dynamic> round(int number, int pk) => {
      'round': number,
      'layers': {
        '1': [_entryJson(pk: pk, status: 'Rejected')],
      },
    };

    test('reads each earlier round with its layers, in the order sent', () {
      final history = SignatoryHistory.tryParse({
        'count': 2,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'next': null,
        'previous': null,
        'results': [round(2, 21), round(1, 11)],
      })!;

      expect(history.rounds.map((r) => r.round), [2, 1]);
      expect(history.rounds.first.layers[1]!.single.pk, 21);
      expect(history.rounds.first.layers[1]!.single.status, 'Rejected');
    });

    test('reads the corrected approver key a past round uses', () {
      final past = _entryJson(pk: 5)
        ..['sequence_approver_information'] =
            _entryJson()['sequence_approver_informtion']
        ..remove('sequence_approver_informtion')
        ..remove('can_approve')
        ..remove('extra_informations');

      final history = SignatoryHistory.tryParse({
        'results': [
          {
            'round': 1,
            'layers': {
              '1': [past],
            },
          },
        ],
      })!;

      final entry = history.rounds.single.layers[1]!.single;
      expect(entry.sequenceApproverInformation.id, 'TCL10126');
      expect(entry.canApprove, isFalse);
    });

    test('is empty, not missing, for a record with no earlier rounds', () {
      final history = SignatoryHistory.tryParse({
        'count': 0,
        'results': <dynamic>[],
      });

      expect(history, isNotNull);
      expect(history!.rounds, isEmpty);
    });

    test('is missing when the response carried no history at all', () {
      expect(SignatoryHistory.tryParse(null), isNull);
      expect(SignatoryHistory.tryParse('nope'), isNull);
    });
  });

  group('SignatoryDetailModel.copyWithFlags', () {
    test('narrows only the flags it is given', () {
      final entry = SignatoryDetailModel.fromJson(
        _entryJson(canApprove: true, canReject: true, canOverrideApprove: true),
      );

      final narrowed = entry.copyWithFlags(
        canApprove: false,
        canOverrideApprove: false,
      );

      expect(narrowed.canApprove, isFalse);
      expect(narrowed.canReject, isTrue);
      expect(narrowed.canOverrideApprove, isFalse);
      expect(narrowed.pk, entry.pk);
      expect(
        narrowed.sequenceApproverInformation.id,
        entry.sequenceApproverInformation.id,
      );
    });
  });
}
