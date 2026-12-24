package com.anilcancakir.magic_device

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * NotificationPermission's Android half: answers `status`, `request` and
 * `openSettings` on `magic_device/notification_permission`.
 *
 * Only Android 13 has a permission to ask for, and only for an app that targets
 * it; for an older target the system shows the dialog by itself. Everywhere
 * else notifications are on or off, and the settings are the way to change it.
 */
internal class NotificationPermission(
    private val context: Context,
) : MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {
    private var binding: ActivityPluginBinding? = null

    /** Who waits for the dialog on screen. They share the one answer. */
    private val waiting = mutableListOf<MethodChannel.Result>()

    private val preferences by lazy {
        context.getSharedPreferences("magic_device_notification_permission", Context.MODE_PRIVATE)
    }

    /** Whether this app can ask at run time at all. */
    private val asksAtRunTime =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.applicationInfo.targetSdkVersion >= Build.VERSION_CODES.TIRAMISU

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "status" ->
                if (isDeclared()) {
                    result.success(status())
                } else {
                    result.error(
                        "permission_not_declared",
                        "Add <uses-permission android:name=\"${Manifest.permission.POST_NOTIFICATIONS}\"/> to the " +
                            "app's AndroidManifest.xml. Without it Android 13 and later keep notifications off.",
                        null,
                    )
                }

            "request" -> request(result)

            "openSettings" -> openSettings(result)

            else -> result.notImplemented()
        }
    }

    fun attach(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    /**
     * Lets an activity go that a configuration change recreates. The dialog
     * stays up and the new activity gets its result, so whoever waits still does.
     */
    fun detachForConfigChange() {
        binding?.removeRequestPermissionsResultListener(this)
        binding = null
    }

    /** Lets the activity go for good. No result can arrive any more. */
    fun detach() {
        detachForConfigChange()
        settle()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false

        // An empty result is an interrupted request: nobody answered it.
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_DENIED) rememberRefusal()

        settle()

        return true
    }

    private fun request(result: MethodChannel.Result) {
        val activity = binding?.activity
        if (activity == null) {
            result.error("no_activity", "The permission dialog needs an activity.", null)
            return
        }

        if (!asksAtRunTime) {
            result.success(status())
            return
        }

        waiting.add(result)
        if (waiting.size > 1) return

        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_CODE)
    }

    /** Answers everyone who waits, once. */
    private fun settle() {
        if (waiting.isEmpty()) return

        val answered = waiting.toList()
        waiting.clear()

        val status = status()
        answered.forEach { it.success(status) }
    }

    private fun status(): String {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.areNotificationsEnabled()) {
            forgetRefusal()
            return "allowed"
        }

        if (!asksAtRunTime) return "refused"

        // The rationale is due after a first refusal, but neither when never
        // asked nor when refused for good: a refusal seen before tells those
        // two apart. Only an activity can say, so without one nothing is final.
        val activity = binding?.activity
        if (activity?.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS) == true) {
            rememberRefusal()
            return "askable"
        }

        return if (activity != null && isRefusalRemembered()) "refused" else "askable"
    }

    private fun openSettings(result: MethodChannel.Result) {
        val activity = binding?.activity
        if (activity == null) {
            result.error("no_activity", "The settings open from an activity.", null)
            return
        }

        // The page of an app without the permission has nothing to switch on.
        result.success(isDeclared() && settingsPages().any { open(it, activity) })
    }

    /** The app's notification page, then its details page, which leads there. */
    private fun settingsPages(): List<Intent> {
        val details =
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", context.packageName, null),
            )
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return listOf(details)

        val notifications =
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)

        return listOf(notifications, details)
    }

    private fun open(
        page: Intent,
        activity: Activity,
    ): Boolean =
        try {
            activity.startActivity(page)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }

    private fun isDeclared(): Boolean {
        if (!asksAtRunTime) return true

        val requested =
            context.packageManager
                .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions

        return requested?.contains(Manifest.permission.POST_NOTIFICATIONS) == true
    }

    /**
     * Kept as the time of this installation: a backup restores the preferences
     * to a new device or a reinstalled app, where the person was never asked.
     */
    private fun rememberRefusal() {
        if (!isRefusalRemembered()) preferences.edit().putLong(REFUSED_IN_INSTALLATION, installedAt()).apply()
    }

    private fun isRefusalRemembered(): Boolean =
        preferences.getLong(REFUSED_IN_INSTALLATION, 0) == installedAt()

    /** A permission that was granted and then reset by the system starts over. */
    private fun forgetRefusal() {
        if (preferences.contains(REFUSED_IN_INSTALLATION)) {
            preferences.edit().remove(REFUSED_IN_INSTALLATION).apply()
        }
    }

    private fun installedAt(): Long =
        context.packageManager.getPackageInfo(context.packageName, 0).firstInstallTime

    private companion object {
        /** Any number other plugins are unlikely to use, within 16 bits. */
        const val REQUEST_CODE = 0x6D64

        const val REFUSED_IN_INSTALLATION = "refused_in_installation"
    }
}
