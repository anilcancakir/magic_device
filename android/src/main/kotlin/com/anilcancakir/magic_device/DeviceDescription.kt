package com.anilcancakir.magic_device

import android.content.Context
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * DeviceInfo's Android half: answers `describe` on `magic_device/info` with the
 * name in the system settings, and the manufacturer and model Dart falls back to.
 *
 * `DEVICE_NAME` is a public global setting from API 25, read without a
 * permission; an older system has no such row and answers null.
 */
internal class DeviceDescription(
    private val context: Context,
) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "describe" ->
                result.success(
                    mapOf(
                        "name" to Settings.Global.getString(context.contentResolver, Settings.Global.DEVICE_NAME),
                        "manufacturer" to Build.MANUFACTURER,
                        "model" to Build.MODEL,
                    ),
                )

            else -> result.notImplemented()
        }
    }
}
