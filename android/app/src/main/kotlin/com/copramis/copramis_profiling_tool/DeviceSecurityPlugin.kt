package com.copramis.copramis_profiling_tool

import android.app.Activity
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

object DeviceSecurityPlugin {
    private const val CHANNEL_NAME = "tz.go.copramis_offline/device_security"

    fun register(flutterEngine: FlutterEngine, activity: Activity) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSecurityStatus" -> result.success(securityStatus(activity))
                "openSecuritySettings" -> result.success(openSecuritySettings(activity))
                else -> result.notImplemented()
            }
        }
    }

    private fun securityStatus(activity: Activity): Map<String, List<String>> {
        val issues = mutableListOf<String>()

        if (globalSettingEnabled(activity, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED)) {
            issues.add("developerOptions")
        }

        return mapOf("issues" to issues)
    }

    private fun globalSettingEnabled(activity: Activity, name: String): Boolean {
        return Settings.Global.getInt(activity.contentResolver, name, 0) == 1
    }

    private fun openSecuritySettings(activity: Activity): Boolean {
        return try {
            activity.startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS))
            true
        } catch (_: Exception) {
            try {
                activity.startActivity(Intent(Settings.ACTION_SETTINGS))
                true
            } catch (_: Exception) {
                false
            }
        }
    }
}
