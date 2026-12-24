package com.anilcancakir.magic_device

import android.app.UiModeManager
import android.content.Context
import android.content.res.Configuration
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * DevicePower's Android half: answers `isTelevision` on `magic_device/television`.
 *
 * The UI mode type is the documented television check; the `leanback` feature
 * only makes an app installable on one.
 *
 * SecureScreen's half is [SecureWindow] and NotificationPermission's is
 * [NotificationPermission]; this hands both the activity. DeviceInfo's is
 * [DeviceDescription].
 */
class MagicDevicePlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel

    private lateinit var secureChannel: MethodChannel

    private lateinit var infoChannel: MethodChannel

    private lateinit var notificationChannel: MethodChannel

    private lateinit var context: Context

    private lateinit var notificationPermission: NotificationPermission

    private val secureWindow = SecureWindow()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "magic_device/television")
        channel.setMethodCallHandler(this)
        secureChannel = MethodChannel(binding.binaryMessenger, "magic_device/secure_screen")
        secureChannel.setMethodCallHandler(secureWindow)
        infoChannel = MethodChannel(binding.binaryMessenger, "magic_device/info")
        infoChannel.setMethodCallHandler(DeviceDescription(context))
        notificationPermission = NotificationPermission(context)
        notificationChannel = MethodChannel(binding.binaryMessenger, "magic_device/notification_permission")
        notificationChannel.setMethodCallHandler(notificationPermission)
    }

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "isTelevision" -> result.success(isTelevision())
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        secureChannel.setMethodCallHandler(null)
        infoChannel.setMethodCallHandler(null)
        notificationChannel.setMethodCallHandler(null)
        // An engine destroyed in a configuration change never hears that its
        // activity is gone for good.
        notificationPermission.detach()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        secureWindow.attach(binding.activity)
        notificationPermission.attach(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        secureWindow.detach()
        notificationPermission.detachForConfigChange()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        secureWindow.detach()
        notificationPermission.detach()
    }

    private fun isTelevision(): Boolean {
        val uiModeManager = context.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager

        return uiModeManager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
    }
}
