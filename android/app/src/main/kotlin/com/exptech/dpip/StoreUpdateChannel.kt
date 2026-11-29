package com.exptech.dpip

import android.content.Context
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Queries Play for the update this account/device is actually eligible for. */
class StoreUpdateChannel(private val manager: AppUpdateManager) :
    MethodChannel.MethodCallHandler {
    constructor(context: Context) : this(AppUpdateManagerFactory.create(context))

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "getAvailableUpdate") {
            result.notImplemented()
            return
        }
        try {
            manager.appUpdateInfo
                .addOnSuccessListener { info ->
                    result.success(
                        if (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE) {
                            mapOf("versionCode" to info.availableVersionCode())
                        } else {
                            null
                        },
                    )
                }
                .addOnFailureListener { error ->
                    result.error("store_update_failed", error.message, null)
                }
        } catch (error: Exception) {
            result.error("store_update_failed", error.message, null)
        }
    }

    companion object {
        const val NAME = "com.exptech.dpip/store_update"
    }
}
