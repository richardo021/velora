package com.example.money_app

import android.os.Build
import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** FlutterFragmentActivity dibutuhkan oleh dialog sidik jari. */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finscan/phone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Folder pribadi aplikasi, tempat catatan disimpan.
                    "folder" -> result.success(filesDir.path)
                    "hideInRecents" -> {
                        hideInRecents(call.arguments as Boolean)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hideInRecents(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        } else if (hide) {
            // Sebelum Android 13 hanya ini caranya, walau tangkapan layar ikut
            // tidak bisa.
            window.addFlags(FLAG_SECURE)
        } else {
            window.clearFlags(FLAG_SECURE)
        }
    }
}
