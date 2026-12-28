package com.tclinformatix.nexora

import android.content.ContentValues
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import android.util.Log
import java.io.File
import android.app.Activity

class MainActivity : FlutterActivity() {
  private val channelName = "com.tclinformatix.nexora/files"
  private var appUpdates: AppUpdateChannel? = null

  companion object {
    private var currentActivity: Activity? = null

    @JvmStatic
    fun getCurrentActivity(): Activity? {
      return currentActivity
    }
  }

  override fun onCreate(savedInstanceState: android.os.Bundle?) {
    super.onCreate(savedInstanceState)
    currentActivity = this
  }

  override fun onDestroy() {
    super.onDestroy()
    currentActivity = null
  }

  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    super.onActivityResult(requestCode, resultCode, data)
    appUpdates?.onActivityResult(requestCode)
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    appUpdates = AppUpdateChannel(this, flutterEngine.dartExecutor.binaryMessenger)

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
      when (call.method) {
        "saveToDownloads" -> {
          try {
            Log.d("FilesChannel", "saveToDownloads called")
            val bytes = call.argument<ByteArray>("bytes")
            val fileName = call.argument<String>("fileName")
            val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
            val subDir = call.argument<String>("subDir") ?: "NEXORA"

            Log.d("FilesChannel", "fileName=$fileName mimeType=$mimeType subDir=$subDir")

            if (bytes == null || fileName.isNullOrEmpty()) {
              Log.e("FilesChannel", "Invalid args: bytes or fileName missing")
              result.error("invalid_args", "bytes and fileName are required", null)
              return@setMethodCallHandler
            }

            val savedRef = saveToDownloads(bytes, fileName, mimeType, subDir)
            Log.d("FilesChannel", "saveToDownloads success: $savedRef")
            result.success(savedRef)
          } catch (e: Exception) {
            Log.e("FilesChannel", "saveToDownloads failed", e)
            result.error("save_failed", e.message, null)
          }
        }

        "openUri" -> {
          try {
            Log.d("FilesChannel", "openUri called")
            val uriStr = call.argument<String>("uri")
            val mimeType = call.argument<String>("mimeType") ?: "*/*"
            Log.d("FilesChannel", "uri=$uriStr mimeType=$mimeType")
            if (uriStr.isNullOrEmpty()) {
              Log.e("FilesChannel", "Invalid args: uri is null or empty")
              result.error("invalid_args", "uri is required", null)
              return@setMethodCallHandler
            }

            val ok = openUri(uriStr, mimeType)
            Log.d("FilesChannel", "openUri result=$ok")
            result.success(ok)
          } catch (e: Exception) {
            Log.e("FilesChannel", "openUri failed", e)
            result.error("open_failed", e.message, null)
          }
        }

        else -> result.notImplemented()
      }
    }
  }

  private fun saveToDownloads(bytes: ByteArray, fileName: String, mimeType: String, subDir: String): String {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
      val relativePath = Environment.DIRECTORY_DOWNLOADS + File.separator + subDir

      val values = ContentValues().apply {
        put(MediaStore.Downloads.DISPLAY_NAME, fileName)
        put(MediaStore.Downloads.MIME_TYPE, mimeType)
        put(MediaStore.Downloads.RELATIVE_PATH, relativePath)
        put(MediaStore.Downloads.IS_PENDING, 1)
      }

      val resolver = applicationContext.contentResolver
      val collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI
      val itemUri = resolver.insert(collection, values) ?: throw IllegalStateException("Failed to create MediaStore record")

      resolver.openOutputStream(itemUri)?.use { it.write(bytes) }

      values.clear()
      values.put(MediaStore.Downloads.IS_PENDING, 0)
      resolver.update(itemUri, values, null, null)

      itemUri.toString()
    } else {
      val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
      val targetDir = File(downloadsDir, subDir)
      if (!targetDir.exists()) targetDir.mkdirs()
      val outFile = File(targetDir, fileName)
      outFile.writeBytes(bytes)

      MediaScannerConnection.scanFile(applicationContext, arrayOf(outFile.absolutePath), arrayOf(mimeType), null)
      outFile.absolutePath
    }
  }

  private fun openUri(uriStr: String, mimeType: String): Boolean {
    Log.d("FilesChannel", "openUri: uri=$uriStr mimeType=$mimeType")
    val intent = Intent(Intent.ACTION_VIEW)
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    return if (uriStr.startsWith("content://")) {
      val uri = Uri.parse(uriStr)
      intent.setDataAndType(uri, mimeType)
      intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      Log.d("FilesChannel", "Starting chooser for content URI")
      currentActivity?.startActivity(Intent.createChooser(intent, "Open with"))
      true
    } else {
      val file = File(uriStr)
      val uri = FileProvider.getUriForFile(applicationContext, applicationContext.packageName + ".fileprovider", file)
      intent.setDataAndType(uri, mimeType)
      intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      Log.d("FilesChannel", "Starting chooser for file path via FileProvider")
      currentActivity?.startActivity(Intent.createChooser(intent, "Open with"))
      true
    }
  }
}
