package com.anilcancakir.magic_device

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * SecureScreen's Android half: answers `setSecure` on
 * `magic_device/secure_screen` with `FLAG_SECURE` on the activity's window.
 *
 * The wanted state outlives the activity, so the window a configuration change
 * creates is protected as soon as it is attached.
 */
internal class SecureWindow : MethodChannel.MethodCallHandler {
    private var activity: Activity? = null

    /** What the Dart side last asked for. */
    private var secure = false

    /**
     * Whether the flag on the current window was added here. A host that secures
     * its own window keeps the flag when the last secure screen lets go.
     */
    private var addedFlag = false

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "setSecure" -> {
                secure = call.arguments == true
                apply()
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    fun attach(activity: Activity) {
        this.activity = activity
        apply()
    }

    /**
     * Lets the activity go. One that lives on without the Flutter view (an
     * add-to-app host) gets its window back; a destroyed one is left alone, so
     * nothing is unprotected on its way out.
     */
    fun detach() {
        if (activity?.isDestroyed == false) clearFlag()

        activity = null
        addedFlag = false
    }

    private fun apply() {
        if (secure) addFlag() else clearFlag()
    }

    private fun addFlag() {
        val window = activity?.window ?: return
        if (window.attributes.flags and WindowManager.LayoutParams.FLAG_SECURE != 0) return

        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        addedFlag = true
    }

    private fun clearFlag() {
        if (!addedFlag) return

        activity?.window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        addedFlag = false
    }
}
