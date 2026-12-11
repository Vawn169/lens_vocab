package io.github.vawn169.lens_vocab

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Mở trang "Thông tin ứng dụng" để người dùng cấp lại quyền đã từ chối.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lens_vocab/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "openAppSettings" -> {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(null)
                }
                // Mở cài đặt giọng đọc (Text-to-Speech) để tải giọng ja/ko/zh… còn thiếu.
                "openTtsSettings" -> {
                    val tries = listOf(
                        Intent("com.android.settings.TTS_SETTINGS"),
                        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                        Intent(Settings.ACTION_SETTINGS),
                    )
                    var opened = false
                    for (intent in tries) {
                        try {
                            startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            opened = true
                            break
                        } catch (_: ActivityNotFoundException) {
                        }
                    }
                    if (opened) result.success(null) else result.error("no_settings", "Không mở được cài đặt giọng đọc", null)
                }
                // Mở trang cài đặt thông báo của app (Android 8+), máy cũ hơn thì mở "Thông tin ứng dụng".
                "openNotificationSettings" -> {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                    }
                    try {
                        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    } catch (_: ActivityNotFoundException) {
                        startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
