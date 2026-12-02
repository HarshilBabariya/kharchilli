package app.gharcha

import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.gharcha/whatsapp")
            .setMethodCallHandler { call, result ->
                if (call.method == "sendToWhatsApp") {
                    val phone = call.argument<String>("phone") ?: ""
                    val message = call.argument<String>("message") ?: ""
                    val imagePath = call.argument<String>("imagePath")
                    result.success(sendToWhatsApp(phone, message, imagePath))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun sendToWhatsApp(phone: String, message: String, imagePath: String?): Boolean {
        val pkg = listOf("com.whatsapp", "com.whatsapp.w4b").firstOrNull {
            packageManager.getLaunchIntentForPackage(it) != null
        } ?: return false

        return try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                setPackage(pkg)
                putExtra("jid", "$phone@s.whatsapp.net")
                putExtra(Intent.EXTRA_TEXT, message)
                if (!imagePath.isNullOrBlank()) {
                    val file = File(imagePath)
                    if (file.exists()) {
                        val uri = FileProvider.getUriForFile(
                            this@MainActivity,
                            "$packageName.gharcha.fileprovider",
                            file
                        )
                        type = "image/*"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("screenshot", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    } else {
                        type = "text/plain"
                    }
                } else {
                    type = "text/plain"
                }
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
