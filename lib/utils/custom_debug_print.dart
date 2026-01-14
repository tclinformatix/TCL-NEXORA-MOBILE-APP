import 'package:flutter/foundation.dart';

void customDebugPrint(String text) {
  if(kDebugMode) {
    debugPrint(text);
  }
}