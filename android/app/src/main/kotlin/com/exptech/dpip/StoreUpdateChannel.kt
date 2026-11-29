package com.exptech.dpip

import android.content.Context
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.InstallException
import com.google.android.play.core.install.model.InstallErrorCode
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
                    val code = (error as? InstallException)?.errorCode
                    result.error(
                        if (code != null && code in NO_UPDATE) "store_unavailable" else "store_update_failed",
                        error.message,
                        code,
                    )
                }
        } catch (error: Exception) {
            result.error("store_update_failed", error.message, null)
        }
    }

    companion object {
        const val NAME = "com.exptech.dpip/store_update"

        /**
         * Play's answers for an install it cannot update — not a fault, and
         * true on every launch while they hold: no Play account owns this
         * install, or the device has no Play Store or no in-app update API.
         * Dart reads `store_unavailable` as "no update" and reports nothing.
         */
        private val NO_UPDATE = setOf(
            InstallErrorCode.ERROR_APP_NOT_OWNED,
            InstallErrorCode.ERROR_API_NOT_AVAILABLE,
            InstallErrorCode.ERROR_PLAY_STORE_NOT_FOUND,
        )
    }
}
