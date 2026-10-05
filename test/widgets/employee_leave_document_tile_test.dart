import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/screens/leaveManagement/utils/employee_leave_document_tile.dart';

Widget _testApp(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SizedBox(width: 320, child: child)),
  );
}

void main() {
  testWidgets('details tile exposes open and download actions', (tester) async {
    var viewed = false;
    var downloaded = false;

    await tester.pumpWidget(
      _testApp(
        EmployeeLeaveDocumentTile(
          fileName: 'medical-certificate.pdf',
          extension: 'pdf',
          onView: () => viewed = true,
          onDownload: () => downloaded = true,
        ),
      ),
    );

    expect(find.byTooltip('Open document'), findsOneWidget);
    expect(find.byTooltip('Download document'), findsOneWidget);
    expect(find.byTooltip('Remove document'), findsNothing);
    expect(find.text('PDF'), findsOneWidget);

    await tester.tap(find.byTooltip('Open document'));
    await tester.tap(find.byTooltip('Download document'));

    expect(viewed, isTrue);
    expect(downloaded, isTrue);
  });

  testWidgets('form tile exposes open and remove actions', (tester) async {
    var viewed = false;
    var removed = false;

    await tester.pumpWidget(
      _testApp(
        EmployeeLeaveDocumentTile(
          fileName: 'supporting-photo.jpg',
          extension: 'jpg',
          onView: () => viewed = true,
          onRemove: () => removed = true,
        ),
      ),
    );

    expect(find.byTooltip('Open document'), findsOneWidget);
    expect(find.byTooltip('Remove document'), findsOneWidget);
    expect(find.byTooltip('Download document'), findsNothing);
    expect(find.text('JPG'), findsOneWidget);

    await tester.tap(find.byTooltip('Open document'));
    await tester.tap(find.byTooltip('Remove document'));

    expect(viewed, isTrue);
    expect(removed, isTrue);
  });
}
