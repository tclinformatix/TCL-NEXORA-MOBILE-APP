// Moves the date, time and date-range picker calls to the app's own
// (lib/widgets/general/app_pickers.dart): typed entry on desktops, a wheel on
// iOS, unchanged on Android. Same arguments, same results.
//
//   dart run tool/migrate_pickers.dart lib/screens/attendance [more paths]
//   dart run tool/migrate_pickers.dart --check lib   # lists, changes nothing
import 'migrate_sheets.dart' show runMigration;

void main(List<String> args) => runMigration(
      args,
      wrapperPath: 'lib/widgets/general/app_pickers.dart',
      import: "import 'package:nexora/widgets/general/app_pickers.dart';",
      renames: {
        'showDatePicker': 'showAppDatePicker',
        'showTimePicker': 'showAppTimePicker',
        'showDateRangePicker': 'showAppDateRangePicker',
      },
    );
