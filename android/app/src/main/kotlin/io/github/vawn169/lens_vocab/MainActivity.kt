package io.github.vawn169.lens_vocab

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val pickBackupRequest = 4233
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // CN 33: chọn file sao lưu bằng trình chọn file của hệ thống (không cần quyền đọc bộ nhớ).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lens_vocab/files").setMethodCallHandler { call, result ->
            when (call.method) {
                "pickBackupFile" -> {
                    if (pendingPick != null) {
                        result.error("busy", "Đang mở trình chọn file", null)
                        return@setMethodCallHandler
                    }
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                    try {
                        pendingPick = result
                        startActivityForResult(intent, pickBackupRequest)
                    } catch (_: ActivityNotFoundException) {
                        pendingPick = null
                        result.error("no_picker", "Máy không có trình chọn file", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        // Mở trang "Thông tin ứng dụng" để người dùng cấp lại quyền đã từ chối.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lens_vocab/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "openAppSettings" -> {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(null)
                }
                // Soạn email báo cáo (Thông tin sản phẩm); chỉ app email mới nhận kiểu mailto.
                "composeEmail" -> {
                    val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
                        .putExtra(Intent.EXTRA_EMAIL, arrayOf(call.argument<String>("to") ?: ""))
                        .putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                        .putExtra(Intent.EXTRA_TEXT, call.argument<String>("body"))
                    try {
                        startActivity(intent)
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    }
                }
                // Phiên bản Android (API level), ví dụ để biết máy có tự báo "Đã sao chép" không (13+).
                "sdkInt" -> result.success(Build.VERSION.SDK_INT)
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

    @Deprecated("Dùng cho trình chọn file sao lưu")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickBackupRequest) return
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        // Chép file đã chọn vào thư mục tạm của app (chạy ở luồng phụ để không đứng giao diện).
        val main = Handler(Looper.getMainLooper())
        Thread {
            try {
                val dir = File(cacheDir, "import").apply { mkdirs() }
                val out = File(dir, "backup-import.lvbak")
                val input = contentResolver.openInputStream(uri) ?: throw IllegalStateException("Không mở được file")
                input.use { src -> out.outputStream().use { dst -> src.copyTo(dst) } }
                main.post { result.success(out.absolutePath) }
            } catch (e: Exception) {
                main.post { result.error("read_failed", e.message, null) }
            }
        }.start()
    }
}
