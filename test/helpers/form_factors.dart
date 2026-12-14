import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The window sizes the app is laid out for, one per kind of device it ships
/// on. Sizes are logical pixels; [pixelRatio] is the device's.
enum FormFactor {
  /// A typical phone, portrait.
  phone(Size(390, 844), 3),

  /// A tablet in portrait, or an iPad in split view: the medium width class.
  tablet(Size(820, 1180), 2),

  /// A laptop or desktop window.
  desktop(Size(1440, 900), 1),

  /// The smallest desktop window the app allows.
  narrowDesktop(Size(800, 600), 1);

  const FormFactor(this.size, this.pixelRatio);

  final Size size;
  final double pixelRatio;

  /// Lays the test's window out as this device, until the test ends.
  void apply(WidgetTester tester) {
    tester.view.physicalSize = size * pixelRatio;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
  }
}
