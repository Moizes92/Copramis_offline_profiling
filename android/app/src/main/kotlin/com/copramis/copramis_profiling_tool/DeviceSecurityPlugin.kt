package com.copramis.copramis_profiling_tool

import android.app.Activity
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

object DeviceSecurityPlugin {
    private const val CHANNEL_NAME = "tz.go.copramis_offline/device_security"

    private val suPaths = arrayOf(
        "/data/local/bin/su",
        "/data/local/su",
        "/data/local/xbin/su",
        "/sbin/su",
        "/su/bin/su",
        "/system/app/Superuser.apk",
        "/system/bin/.ext/.su",
        "/system/bin/failsafe/su",
        "/system/bin/su",
        "/system/sd/xbin/su",
        "/system/usr/we-need-root/su-backup",
        "/system/xbin/mu",
        "/system/xbin/su",
    )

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
        if (globalSettingEnabled(activity, Settings.Global.ADB_ENABLED)) {
            issues.add("usbDebugging")
        }
        if (isEmulator()) issues.add("simulator")
        if (isRooted()) issues.add("compromisedDevice")
        if (isAppDebuggable(activity)) issues.add("developmentBuild")

        return mapOf("issues" to issues)
    }

    private fun globalSettingEnabled(activity: Activity, name: String): Boolean {
        return Settings.Global.getInt(activity.contentResolver, name, 0) == 1
    }

    private fun isAppDebuggable(activity: Activity): Boolean {
        return activity.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
    }

    private fun isEmulator(): Boolean {
        val fingerprint = Build.FINGERPRINT.lowercase(Locale.US)
        val model = Build.MODEL.lowercase(Locale.US)
        val manufacturer = Build.MANUFACTURER.lowercase(Locale.US)
        val brand = Build.BRAND.lowercase(Locale.US)
        val device = Build.DEVICE.lowercase(Locale.US)
        val product = Build.PRODUCT.lowercase(Locale.US)
        val hardware = Build.HARDWARE.lowercase(Locale.US)

        return fingerprint.startsWith("generic") ||
            fingerprint.contains("emulator") ||
            fingerprint.contains("unknown") ||
            model.contains("google_sdk") ||
            model.contains("emulator") ||
            model.contains("android sdk built for") ||
            manufacturer.contains("genymotion") ||
            (brand.startsWith("generic") && device.startsWith("generic")) ||
            product.contains("sdk") ||
            product.contains("emulator") ||
            product.contains("simulator") ||
            hardware.contains("goldfish") ||
            hardware.contains("ranchu") ||
            hardware.contains("vbox86")
    }

    private fun isRooted(): Boolean {
        return Build.TAGS?.contains("test-keys") == true ||
            suPaths.any { File(it).exists() }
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
