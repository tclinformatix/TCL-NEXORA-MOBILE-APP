import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:toastification/toastification.dart';

import '../../theme/app_status_colors.dart';
import '../../utils/custom_debug_print.dart';

/// An enum for the different types of toast messages,
/// used to customize the appearance of the toast on Windows, MacOS, and Web.
///
/// Available types are:
/// - [ToastType.success]: Green color.
/// - [ToastType.error]: Red color.
/// - [ToastType.warning]: Orange color.
/// - [ToastType.info]: Blue color.
enum ToastType {
  success,
  error,
  warning,
  info,
}

/// Custom Toast Widget
///
/// Uses [Fluttertoast.showToast] for Android and iOS.
///
/// Uses [toastification.show] for Windows, MacOS, Linux and Web.
///
/// Uses [debugPrint] for other platforms.
class CustomToast {

  /// Returns a [Color] based on the [ToastType].
  /// To be used by the [Fluttertoast.showToast] method.
  static Color _getToastColor(ToastType? type) {
    // The platform draws white text on it, whatever the app theme is.
    final tone = switch (type) {
      ToastType.success => StatusTone.success,
      ToastType.error => StatusTone.danger,
      ToastType.warning => StatusTone.warning,
      ToastType.info || null => StatusTone.info,
    };
    return AppStatusColors.light.solid(tone);
  }

  /// Returns a [ToastificationType] based on the [ToastType].
  /// To be used by the [toastification.show] method
  static ToastificationType _getToastificationType(ToastType? type) {
    switch (type) {
      case ToastType.success:
        return ToastificationType.success;
      case ToastType.error:
        return ToastificationType.error;
      case ToastType.warning:
        return ToastificationType.warning;
      case ToastType.info:
        return ToastificationType.info;
      default:
        return ToastificationType.info;
    }
  }

  /// Shows a toast message.
  ///
  /// [message] is the message to be displayed.
  ///
  /// [type] is optional and can be used to customize the appearance of the toast.
  /// If it is not provided, it will default to [ToastType.info].
  static void showToast(String message, {ToastType? type}) {
    if(Platform.isAndroid || Platform.isIOS) {
      Fluttertoast.showToast(
        msg: message,
        backgroundColor: _getToastColor(type),
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG
      );
    }
    else if(Platform.isWindows || Platform.isMacOS || Platform.isLinux || kIsWeb) {
      toastification.show(
        style: ToastificationStyle.minimal,
        type: _getToastificationType(type),
        title: Text(message),
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: true,
      );
    }
    else {
      customDebugPrint(message);
    }
  }
}