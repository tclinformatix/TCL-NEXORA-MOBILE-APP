import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/providers/employeeProviders/edit_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_details_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

Future<EmployeeDetailsProvider> _details(
  WidgetTester tester,
  EmployeeFakes fakes, {
  Set<String> denied = const {},
}) async {
  sizeForEmployees(tester);
  await tester.pumpWidget(
    employeeApp(
      fakes,
      denied: denied,
      home: const SizedBox(key: Key('host')),
    ),
  );
  final context = tester.element(find.byKey(const Key('host')));
  final provider = context.read<EmployeeDetailsProvider>();
  await provider.checkActionPermissions(context: context, forceRefresh: true);
  return provider;
}

Future<EditEmployeeProvider> _edit(
  WidgetTester tester,
  EmployeeFakes fakes, {
  Set<String> denied = const {},
}) async {
  sizeForEmployees(tester);
  await tester.pumpWidget(
    employeeApp(
      fakes,
      denied: denied,
      home: const SizedBox(key: Key('host')),
    ),
  );
  final context = tester.element(find.byKey(const Key('host')));
  final provider = context.read<EditEmployeeProvider>();
  await provider.checkActionPermissions(context: context, forceRefresh: true);
  return provider;
}

void main() {
  group('employee details', () {
    testWidgets('loads the employee and what the user may do to them', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _details(tester, fakes);

      await provider.load('EMP-001');

      expect(provider.detailStatus, DataUiStatus.loaded);
      expect(provider.detail?.employeeId, 'EMP-001');
      expect(fakes.details.detailRequests, ['EMP-001']);
      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasUpdatePermission, isTrue);
      expect(provider.hasDeletePermission, isTrue);
      expect(provider.hasAuditViewPermission, isTrue);
      expect(provider.hasAuditViewModelPermission, isTrue);
    });

    testWidgets('a permission that is denied is not granted', (tester) async {
      final provider = await _details(
        tester,
        EmployeeFakes(),
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasUpdatePermission, isFalse);
      expect(provider.hasDeletePermission, isFalse);
      expect(provider.hasAuditViewPermission, isFalse);
      expect(provider.hasAuditViewModelPermission, isTrue);
    });

    testWidgets('a failure keeps the backend\'s message', (tester) async {
      final fakes = EmployeeFakes();
      fakes.details.detailError = employeeError(
        'Employee not found',
        statusCode: 404,
      );
      final provider = await _details(tester, fakes);

      await provider.load('EMP-404');

      expect(provider.detailStatus, DataUiStatus.error);
      expect(provider.detailError, 'Employee not found');
      expect(provider.detail, isNull);
    });

    testWidgets('a section reads its records the first time it is opened', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');
      expect(fakes.details.recordRequests, isEmpty);

      await provider.openSection(EmployeeSection.basic);
      await provider.openSection(EmployeeSection.basic);

      expect(fakes.details.recordRequests, ['personal:EMP-001']);
      expect(provider.personal.isReady, isTrue);
      expect(provider.personal.data?.fathersName, 'Rahim Doe');
      expect(provider.statusChanges, hasLength(1));
    });

    testWidgets(
      'Contact reads the contact details and the emergency contacts',
      (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');

        await provider.openSection(EmployeeSection.contact);

        expect(
          fakes.details.recordRequests,
          unorderedEquals(['contact:EMP-001', 'emergency:EMP-001']),
        );
        expect(provider.contact.data?.personalEmail, 'jane@home.test');
        expect(provider.emergencyContacts.data?.single.name, 'Rahim Doe');
      },
    );

    testWidgets('a record the employee does not have is missing, not failed', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');

      await provider.openSection(EmployeeSection.bank);

      expect(provider.bank.isMissing, isTrue);
      expect(provider.bank.hasFailed, isFalse);
      expect(provider.bank.data, isNull);
    });

    testWidgets('a record that cannot be read says why and can be retried', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.details.recordErrors[EmployeeSubsection.bank] = employeeError(
        'Server error',
        statusCode: 500,
      );
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');
      await provider.openSection(EmployeeSection.bank);
      expect(provider.bank.hasFailed, isTrue);
      expect(provider.bank.error, 'Server error');

      fakes.details.recordErrors.clear();
      fakes.details.records[EmployeeSubsection.bank] = {
        'bank_name': 'City Bank',
      };
      await provider.reloadRecord(EmployeeSubsection.bank);

      expect(provider.bank.isReady, isTrue);
      expect(provider.bank.data?.bankName, 'City Bank');
    });

    testWidgets('a refresh reads the employee and the opened sections again', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');
      await provider.openSection(EmployeeSection.nationality);
      fakes.details.detailRequests.clear();
      fakes.details.recordRequests.clear();

      await provider.refresh();

      expect(fakes.details.detailRequests, ['EMP-001']);
      expect(fakes.details.recordRequests, ['nationality:EMP-001']);
    });

    testWidgets('the status changes come a page at a time', (tester) async {
      final fakes = EmployeeFakes();
      fakes.details.statusChanges = [
        for (var i = 1; i <= 12; i++) statusChangeJson(id: i),
      ];
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');

      await provider.loadStatusChanges();
      expect(provider.statusChanges, hasLength(10));
      expect(provider.hasMoreStatusChanges, isTrue);

      await provider.loadStatusChanges(more: true);
      expect(provider.statusChanges, hasLength(12));
      expect(provider.hasMoreStatusChanges, isFalse);
    });

    testWidgets('no status change is an empty history', (tester) async {
      final fakes = EmployeeFakes();
      fakes.details.statusChanges = [];
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');

      await provider.loadStatusChanges();

      expect(provider.statusChangesStatus, DataUiStatus.empty);
    });

    testWidgets('a history is asked for by the record\'s own id', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _details(tester, fakes);
      await provider.load('EMP-001');

      await provider.fetchSectionHistory(EmployeeSubsection.bank, 'EMP-001');
      await provider.fetchSectionHistory(EmployeeSubsection.emergency, '3');
      await provider.fetchSectionHistory(EmployeeSubsection.schedule, '9');

      expect(fakes.details.historyRequests, [
        'bank:EMP-001',
        'emergency:3',
        'schedule:9',
      ]);
    });

    group('photo', () {
      testWidgets('uploads it alone and keeps the page loaded', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');
        fakes.details.detailJson = {
          ...fakes.details.detailJson,
          'employee_photo_url': 'https://example.com/new.png',
        };
        final statuses = <DataUiStatus>[];
        provider.addListener(() => statuses.add(provider.detailStatus));
        final file = TestEmployeeFile('face.png', size: 10);

        expect(await provider.uploadPhoto(file), isTrue);

        final write = fakes.details.writes.single;
        expect(write.id, 'EMP-001');
        expect(write.fields, isEmpty);
        expect(write.files, {'employee_photo': file});
        expect(provider.detail?.photoUrl, 'https://example.com/new.png');
        expect(statuses, everyElement(DataUiStatus.loaded));
        expect(provider.isUploadingPhoto, isFalse);

        // Lets the success toast run out.
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));
      });

      testWidgets('is refused without the right to update', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(
          tester,
          fakes,
          denied: const {'update'},
        );
        await provider.load('EMP-001');

        expect(
          await provider.uploadPhoto(TestEmployeeFile('face.png', size: 10)),
          isFalse,
        );
        expect(fakes.details.writes, isEmpty);
      });
    });

    group('emergency contacts', () {
      testWidgets('a new one is filed under the employee', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');
        await provider.openSection(EmployeeSection.contact);

        final saved = await provider.saveEmergencyContact(
          fields: {
            'employee_emergency_contact_name': 'Salma',
            'employee_emergency_contact_relationship': 'Mother',
            'employee_emergency_contact_no': '01933333333',
            'employee_emergency_contact_address': null,
          },
        );

        expect(saved, isTrue);
        final write = fakes.details.writes.single;
        expect(write.kind, 'create');
        expect(write.subsection, EmployeeSubsection.emergency);
        expect(write.fields['employee_id'], 'EMP-001');
        expect(provider.emergencyContacts.data, hasLength(2));
        await settleEmployeeToasts(tester);
      });

      testWidgets('a change goes to the contact\'s own id', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');
        await provider.openSection(EmployeeSection.contact);

        await provider.saveEmergencyContact(
          contactId: 1,
          fields: {'employee_emergency_contact_no': '01944444444'},
        );

        final write = fakes.details.writes.single;
        expect(write.kind, 'update');
        expect(write.id, '1');
        expect(provider.emergencyContacts.data?.single.number, '01944444444');
        await settleEmployeeToasts(tester);
      });

      testWidgets('a refusal is not a save', (tester) async {
        final fakes = EmployeeFakes();
        fakes.details.writeError = employeeError('Number already used');
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');
        await provider.openSection(EmployeeSection.contact);

        final saved = await provider.saveEmergencyContact(
          fields: {'employee_emergency_contact_name': 'Salma'},
        );

        expect(saved, isFalse);
        expect(provider.emergencyContacts.data, hasLength(1));
        await settleEmployeeToasts(tester);
      });

      testWidgets('removing the last one leaves none on file', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');
        await provider.openSection(EmployeeSection.contact);

        final removed = await provider.deleteEmergencyContact(
          provider.emergencyContacts.data!.single,
        );

        expect(removed, isTrue);
        expect(fakes.details.writes.single.kind, 'delete');
        expect(fakes.details.writes.single.id, '1');
        expect(provider.emergencyContacts.isMissing, isTrue);
        await settleEmployeeToasts(tester);
      });
    });

    group('delete', () {
      testWidgets('removes the employee', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');

        final deleted = await provider.deleteEmployee();

        expect(deleted, isTrue);
        expect(fakes.details.deleted, ['EMP-001']);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a refusal keeps the employee', (tester) async {
        final fakes = EmployeeFakes();
        fakes.details.deleteError = employeeError('Employee is in use');
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');

        final deleted = await provider.deleteEmployee();

        expect(deleted, isFalse);
        expect(fakes.details.deleted, isEmpty);
        expect(provider.isDeleting, isFalse);
        await settleEmployeeToasts(tester);
      });
    });

    group('payroll statement', () {
      const march = EmployeePayrollExportRequest(
        month: 3,
        year: 2026,
        format: EmployeePayrollFormat.pdf,
      );

      testWidgets('is exported for the employee\'s own company', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');

        final saved = await provider.exportPayroll(march);

        expect(saved, isTrue);
        final export = fakes.details.exports.single;
        expect(export.companyId, 7);
        expect(export.employeeId, 'EMP-001');
        expect(export.query['month'], '3');
        expect(export.query['file_format'], 'pdf');
        await settleEmployeeToasts(tester);
      });

      testWidgets('a format without permission is not exported', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        final provider = await _details(
          tester,
          fakes,
          denied: const {'excel_export'},
        );
        await provider.load('EMP-001');

        final saved = await provider.exportPayroll(
          const EmployeePayrollExportRequest(
            month: 3,
            year: 2026,
            format: EmployeePayrollFormat.excel,
          ),
        );

        expect(saved, isFalse);
        expect(fakes.details.exports, isEmpty);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a failure is reported and nothing is saved', (tester) async {
        final fakes = EmployeeFakes();
        fakes.details.exportError = employeeError('No payroll for that month');
        final provider = await _details(tester, fakes);
        await provider.load('EMP-001');

        final saved = await provider.exportPayroll(march);

        expect(saved, isFalse);
        expect(provider.isExportingPayroll, isFalse);
        await settleEmployeeToasts(tester);
      });
    });

    testWidgets('a reset forgets the employee', (tester) async {
      final provider = await _details(tester, EmployeeFakes());
      await provider.load('EMP-001');
      await provider.openSection(EmployeeSection.basic);

      provider.resetDataAndState();

      expect(provider.detail, isNull);
      expect(provider.detailStatus, DataUiStatus.initial);
      expect(provider.personal.status, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });
  });

  group('edit employee', () {
    testWidgets('fills the form from the employee\'s records', (tester) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);

      await provider.loadEmployee('EMP-001');

      final d = provider.draft;
      expect(provider.employeeId, 'EMP-001');
      expect(d.firstName, 'Jane');
      expect(d.companyId, 7);
      expect(d.fathersName, 'Rahim Doe');
      expect(d.workShiftId, 21);
      expect(provider.exists(AddEmployeeStep.personal), isTrue);
      expect(provider.exists(AddEmployeeStep.bank), isFalse);
      expect(provider.hasUnsavedChanges, isFalse);
    });

    testWidgets('a load that fails says so', (tester) async {
      final fakes = EmployeeFakes();
      fakes.details.detailError = employeeError('Employee not found');
      final provider = await _edit(tester, fakes);

      await provider.loadEmployee('EMP-404');

      expect(provider.hasUnsavedChanges, isFalse);
      expect(provider.exists(AddEmployeeStep.personal), isFalse);
    });

    testWidgets('a changed step is modified, the others are not', (
      tester,
    ) async {
      final provider = await _edit(tester, EmployeeFakes());
      await provider.loadEmployee('EMP-001');

      provider.draft.fathersName = 'Someone Else';

      expect(provider.isModified(AddEmployeeStep.personal), isTrue);
      expect(provider.isModified(AddEmployeeStep.contact), isFalse);
      expect(
        provider.stateOf(AddEmployeeStep.personal),
        AddEmployeeStepState.modified,
      );
      expect(provider.unsavedStepCount, 1);
    });

    testWidgets('a step that is saved updates only its own record', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft.fathersName = 'Someone Else';

      final outcome = await provider.saveStep(AddEmployeeStep.personal);

      expect(outcome, EmployeeStepSave.saved);
      final write = fakes.details.writes.single;
      expect(write.kind, 'update');
      expect(write.subsection, EmployeeSubsection.personal);
      expect(write.id, 'EMP-001');
      expect(write.fields['employee_fathers_name'], 'Someone Else');
      expect(provider.isModified(AddEmployeeStep.personal), isFalse);
      await settleEmployeeToasts(tester);
    });

    testWidgets('the work schedule is updated by its own id', (tester) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft.scheduleEffectiveFrom = DateTime(2026, 3, 1);

      final outcome = await provider.saveStep(AddEmployeeStep.schedule);

      expect(outcome, EmployeeStepSave.saved);
      expect(fakes.details.writes.single.id, '9');
      await settleEmployeeToasts(tester);
    });

    testWidgets('the employee\'s own record is updated through its route', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft.firstName = 'Janet';

      final outcome = await provider.saveStep(AddEmployeeStep.basic);

      expect(outcome, EmployeeStepSave.saved);
      final write = fakes.details.writes.single;
      expect(write.subsection, isNull);
      expect(write.fields['employee_first_name'], 'Janet');
      expect(provider.employeeName, contains('Janet'));
      await settleEmployeeToasts(tester);
    });

    testWidgets('a record the employee lacks is filed, naming the employee', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft
        ..bankName = 'City Bank'
        ..branchName = 'Gulshan'
        ..accountHolder = 'Jane Doe'
        ..accountNumber = '1234567890';

      final outcome = await provider.saveStep(AddEmployeeStep.bank);

      expect(outcome, EmployeeStepSave.saved);
      final write = fakes.details.writes.single;
      expect(write.kind, 'create');
      expect(write.subsection, EmployeeSubsection.bank);
      expect(write.fields['employee_id'], 'EMP-001');
      expect(provider.exists(AddEmployeeStep.bank), isTrue);
      await settleEmployeeToasts(tester);
    });

    testWidgets('a step with nothing changed writes nothing', (tester) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');

      final outcome = await provider.saveStep(AddEmployeeStep.personal);

      expect(outcome, EmployeeStepSave.unchanged);
      expect(fakes.details.writes, isEmpty);
      await settleEmployeeToasts(tester);
    });

    testWidgets('a step with a problem is not sent', (tester) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft.personalEmail = 'not-an-email';

      final outcome = await provider.saveStep(AddEmployeeStep.contact);

      expect(outcome, EmployeeStepSave.invalid);
      expect(fakes.details.writes, isEmpty);
      await settleEmployeeToasts(tester);
    });

    testWidgets('a refusal keeps the changes', (tester) async {
      final fakes = EmployeeFakes();
      fakes.details.writeError = employeeError('Invalid father name');
      final provider = await _edit(tester, fakes);
      await provider.loadEmployee('EMP-001');
      provider.draft.fathersName = 'Someone Else';

      final outcome = await provider.saveStep(AddEmployeeStep.personal);

      expect(outcome, EmployeeStepSave.failed);
      expect(provider.isModified(AddEmployeeStep.personal), isTrue);
      expect(provider.isSaving, isFalse);
      await settleEmployeeToasts(tester);
    });

    testWidgets('without the right to update nothing is written', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      final provider = await _edit(tester, fakes, denied: const {'update'});
      await provider.loadEmployee('EMP-001');
      provider.draft.fathersName = 'Someone Else';

      final outcome = await provider.saveStep(AddEmployeeStep.personal);

      expect(outcome, EmployeeStepSave.failed);
      expect(fakes.details.writes, isEmpty);
      await settleEmployeeToasts(tester);
    });

    group('an optional record that is emptied', () {
      Future<EditEmployeeProvider> withBank(
        WidgetTester tester,
        EmployeeFakes fakes,
      ) async {
        fakes.details.records[EmployeeSubsection.bank] = {
          'bank_name': 'City Bank',
          'branch_name': 'Gulshan',
          'account_holder_name': 'Jane Doe',
          'account_number': '1234567890',
          'account_type': 'Salary',
        };
        final provider = await _edit(tester, fakes);
        await provider.loadEmployee('EMP-001');
        return provider;
      }

      testWidgets('is offered for removal, not saved blank', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await withBank(tester, fakes);
        provider.draft.clearStep(AddEmployeeStep.bank);

        final outcome = await provider.saveStep(AddEmployeeStep.bank);

        expect(outcome, EmployeeStepSave.wantsRemoval);
        expect(fakes.details.writes, isEmpty);
      });

      testWidgets('is removed from the employee on confirmation', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        final provider = await withBank(tester, fakes);
        provider.draft.clearStep(AddEmployeeStep.bank);

        final removed = await provider.removeStep(AddEmployeeStep.bank);

        expect(removed, isTrue);
        expect(fakes.details.writes.single.kind, 'delete');
        expect(fakes.details.writes.single.subsection, EmployeeSubsection.bank);
        expect(provider.exists(AddEmployeeStep.bank), isFalse);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a required step is never removed', (tester) async {
        final fakes = EmployeeFakes();
        final provider = await _edit(tester, fakes);
        await provider.loadEmployee('EMP-001');

        final removed = await provider.removeStep(AddEmployeeStep.personal);

        expect(removed, isFalse);
        expect(fakes.details.writes, isEmpty);
      });
    });

    testWidgets('discarding a step puts back what the server has', (
      tester,
    ) async {
      final provider = await _edit(tester, EmployeeFakes());
      await provider.loadEmployee('EMP-001');
      provider.draft.fathersName = 'Someone Else';

      provider.discardStep(AddEmployeeStep.personal);

      expect(provider.draft.fathersName, 'Rahim Doe');
      expect(provider.isModified(AddEmployeeStep.personal), isFalse);
    });

    testWidgets('every step can be opened without finishing the last', (
      tester,
    ) async {
      final provider = await _edit(tester, EmployeeFakes());
      await provider.loadEmployee('EMP-001');
      provider.draft.fathersName = 'Someone Else';

      expect(provider.goNext(), isTrue);
      expect(provider.isModified(AddEmployeeStep.personal), isTrue);
    });
  });
}
