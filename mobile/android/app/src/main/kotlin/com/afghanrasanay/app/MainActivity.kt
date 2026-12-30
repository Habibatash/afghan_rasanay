package com.afghanrasanay.app

import android.content.ContentValues
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    private var initialDeepLink: String? = null
    private var deepLinkChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.navigationBarDividerColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }
        initialDeepLink = intent?.dataString
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString
        if (!link.isNullOrBlank()) {
            initialDeepLink = link
            deepLinkChannel?.invokeMethod("onDeepLink", link)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deepLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "afghan_rasanay/deep_links"
        )
        deepLinkChannel?.setMethodCallHandler { call, result ->
            if (call.method == "getInitialLink") {
                result.success(initialDeepLink)
                initialDeepLink = null
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "afghan_rasanay/gallery_media"
        ).setMethodCallHandler { call, result ->
            if (call.method != "saveMedia") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val sourcePath = call.argument<String>("path")
            val displayName = call.argument<String>("displayName")?.takeIf { it.isNotBlank() }
            val mimeType = call.argument<String>("mimeType")?.takeIf { it.isNotBlank() }
            if (sourcePath.isNullOrBlank() || displayName == null || mimeType == null) {
                result.error("invalid_arguments", "د فایل معلومات نیمګړي دي.", null)
                return@setMethodCallHandler
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                result.error("unsupported_android_version", "مستقیم Gallery خوندي کول Android 10 یا نوې نسخه غواړي.", null)
                return@setMethodCallHandler
            }
            val source = File(sourcePath)
            if (!source.isFile) {
                result.error("source_not_found", "د خوندي کولو فایل ونه موندل شو.", null)
                return@setMethodCallHandler
            }
            var insertedUri: Uri? = null
            try {
                val isVideo = mimeType.startsWith("video/")
                val collection = if (isVideo) {
                    MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                } else {
                    MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                }
                val relativeDirectory = if (isVideo) {
                    Environment.DIRECTORY_MOVIES + "/Afghan Rasanay"
                } else {
                    Environment.DIRECTORY_PICTURES + "/Afghan Rasanay"
                }
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDirectory)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                insertedUri = contentResolver.insert(collection, values)
                    ?: throw IOException("د MediaStore ریکارډ جوړ نه شو.")
                contentResolver.openOutputStream(insertedUri!!, "w")?.use { output ->
                    source.inputStream().use { input -> input.copyTo(output) }
                } ?: throw IOException("د Gallery فایل خلاص نه شو.")
                val completed = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                contentResolver.update(insertedUri!!, completed, null, null)
                result.success(insertedUri.toString())
            } catch (error: Exception) {
                insertedUri?.let { contentResolver.delete(it, null, null) }
                result.error("gallery_save_failed", error.message ?: "Gallery ته خوندي کول ناکام شول.", null)
            }
        }
    }
}
