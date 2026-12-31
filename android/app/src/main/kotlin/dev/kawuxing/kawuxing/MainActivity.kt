package dev.kawuxing.kawuxing

import android.app.ActivityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kawuxing/graphics")
            .setMethodCallHandler { call, result ->
                if (call.method == "glesVersion") {
                    val manager = getSystemService(ActivityManager::class.java)
                    result.success(manager?.deviceConfigurationInfo?.reqGlEsVersion)
                } else {
                    result.notImplemented()
                }
            }

        // 仅用于视觉测试：adb shell am start ... --es prefill "0,1,2,…"
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kawuxing/debug")
            .setMethodCallHandler { call, result ->
                if (call.method == "getPrefill") {
                    result.success(intent?.getStringExtra("prefill") ?: "")
                } else {
                    result.notImplemented()
                }
            }
    }
}
