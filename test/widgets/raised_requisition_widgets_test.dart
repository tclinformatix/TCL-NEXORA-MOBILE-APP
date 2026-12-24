import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/procurementManagement/raised_requisition_models.dart';
import 'package:nexora/screens/procurementManagement/utils/raised_requisition_widgets.dart';
import 'package:nexora/theme/app_theme.dart';

void main() {
  test('every stage of a raise has its own colour', () {
    final colours = {
      for (final status in [
        RaisedStatus.pending,
        RaisedStatus.rfq,
        RaisedStatus.poCreated,
        RaisedStatus.poApproved,
        RaisedStatus.cancelled,
      ])
        status: raisedStatusColor(status),
    };

    expect(colours.values.toSet(), hasLength(5));
    expect(colours[RaisedStatus.cancelled], AppTheme.dangerColor);
    expect(colours[RaisedStatus.poApproved], Colors.teal);
  });

  test('a status the app does not know is neutral', () {
    expect(raisedStatusColor('SOMETHING_NEW'), Colors.blueGrey);
  });
}
