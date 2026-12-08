package com.tclinformatix.nexora

import android.app.Activity
import android.util.Log
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play in-app updates, immediate flow only: Play's own full-screen
 * update page. The Dart side is `lib/services/app_update_service.dart`.
 *
 * Play compares version codes, and answers only for an install it knows about
 * (from a Play track or internal app sharing); otherwise `check` fails.
 */
class AppUpdateChannel(private val activity: Activity, messenger: BinaryMessenger) {
  private val manager = AppUpdateManagerFactory.create(activity)

  // The Dart call waiting for the update page to close.
  private var pendingResult: MethodChannel.Result? = null

  init {
    MethodChannel(messenger, "com.tclinformatix.nexora/app_update")
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "check" -> check(result)
          "startImmediateUpdate" -> startImmediateUpdate(result)
          else -> result.notImplemented()
        }
      }
  }

  private fun check(result: MethodChannel.Result) {
    manager.appUpdateInfo
      .addOnSuccessListener { info ->
        when (info.updateAvailability()) {
          UpdateAvailability.UPDATE_AVAILABLE -> result.success("available")
          UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS -> result.success("inProgress")
          UpdateAvailability.UPDATE_NOT_AVAILABLE -> result.success("none")
          else -> result.error("unknown", "Play could not tell whether there is an update", null)
        }
      }
      .addOnFailureListener { e -> result.error("check_failed", e.message, null) }
  }

  /** Answers true if the update page was shown, once it has been closed. */
  private fun startImmediateUpdate(result: MethodChannel.Result) {
    if (pendingResult != null) {
      result.success(true)
      return
    }
    pendingResult = result

    // An AppUpdateInfo starts one flow only, so a fresh one is asked for.
    manager.appUpdateInfo
      .addOnSuccessListener { info ->
        val options = AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build()
        val canStart = info.updateAvailability() != UpdateAvailability.UPDATE_NOT_AVAILABLE &&
          info.isUpdateTypeAllowed(options)
        val started = canStart && try {
          manager.startUpdateFlowForResult(info, activity, options, REQUEST_CODE)
        } catch (e: Exception) {
          Log.e(TAG, "Could not start the update flow", e)
          false
        }
        if (!started) finish(false)
      }
      .addOnFailureListener { e ->
        Log.e(TAG, "Could not start the update flow", e)
        finish(false)
      }
  }

  fun onActivityResult(requestCode: Int) {
    // Whatever the outcome, the Dart side asks again; a completed update
    // restarts the app before this is reached.
    if (requestCode == REQUEST_CODE) finish(true)
  }

  private fun finish(shown: Boolean) {
    pendingResult?.success(shown)
    pendingResult = null
  }

  private companion object {
    const val TAG = "AppUpdateChannel"
    const val REQUEST_CODE = 7301
  }
}
