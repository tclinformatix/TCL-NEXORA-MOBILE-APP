import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:toastification/toastification.dart';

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
/// Uses [toastification.show] for Windows, MacOS, and Web.
///
/// Uses [debugPrint] for other platforms.
class CustomToast {

  /// Returns a [Color] based on the [ToastType].
  /// To be used by the [Fluttertoast.showToast] method.
  static _getToastColor(ToastType? type) {
    switch (type) {
      case ToastType.success:
        return Colors.green;
      case ToastType.error:
        return Colors.red;
      case ToastType.warning:
        return Colors.orange;
      case ToastType.info:
        return Colors.blue;
      default:
        return Colors.blue;
    }
  }

  /// Returns a [ToastificationType] based on the [ToastType].
  /// To be used by the [toastification.show] method
  static _getToastificationType(ToastType? type) {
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
  /// [context] must be provided for Windows, MacOS, and Web implementation.
  ///
  /// [message] is the message to be displayed.
  ///
  /// [type] is optional and can be used to customize the appearance of the toast.
  /// If it is not provided, it will default to [ToastType.info].
  static void showToast(BuildContext context, String message, {ToastType? type}) {
    if(Platform.isAndroid || Platform.isIOS) {
      Fluttertoast.showToast(
        msg: message,
        backgroundColor: _getToastColor(type),
        textColor: Colors.white,
      );
    }
    else if(Platform.isWindows || Platform.isMacOS || kIsWeb) {
      toastification.show(
        context: context,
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