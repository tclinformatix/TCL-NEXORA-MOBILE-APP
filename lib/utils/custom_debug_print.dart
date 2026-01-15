import 'package:flutter/foundation.dart';

/// Print debug message only in debug mode.
void customDebugPrint(String text) => kDebugMode ? debugPrint(text) : null;