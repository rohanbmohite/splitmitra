package com.rohan.splitmitra

import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.rohan.splitmitra/settings"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                
"openDeveloperOptions" -> {
    try {
        val intent = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
        startActivity(intent)
        result.success(null)
    } catch (e: Exception) {
        result.error(
            "SETTINGS_ERROR",
            "Unable to open Developer Options",
            e.message
        )
    }
}

                "isDeveloperModeEnabled" -> {
                    val isEnabled = Settings.Global.getInt(
                        contentResolver,
                        Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
                        0
                    ) != 0
                    result.success(isEnabled)
                }
                else -> result.notImplemented()
            }
        }
    }
}