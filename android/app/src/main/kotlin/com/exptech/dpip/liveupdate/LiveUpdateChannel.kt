package com.exptech.dpip.liveupdate

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The Dart side's way to the Live Update (`live_update_notifier.dart`).
 *
 * Registered on **every** engine through `EngineChannels` (see
 * `DpipApplication`), not in MainActivity: a push that arrives while the app
 * is not running is handled on awesome_notifications_fcm's own background
 * engine, which MainActivity never configures.
 *
 * - `post` draws one report and answers what became of it
 *   ([LiveUpdateNotifier.Outcome.wire]).
 * - `cancel` takes the one for a key down now (the test page's scenario,
 *   cut short).
 * - `availability` answers whether one could be drawn right now, without
 *   drawing anything.
 * - `openSettings` opens the system page that turns it off or back on
 *   ([LiveUpdateSettings]) and answers which one
 *   ([LiveUpdateSettings.Page.wire]).
 * - `observer` answers where the device is as the app stored it
 *   ([LiveUpdateObserver]), `{lat, lng}` or null, for the local estimate the
 *   Dart side computes.
 */
class LiveUpdateChannel(
    context: Context,
    private val notifier: LiveUpdateNotifier = LiveUpdateNotifier.shared(context),
    private val observer: () -> LiveUpdateObserver.Point? = {
        LiveUpdateObserver.point(context.applicationContext)
    },
    private val openSettings: () -> LiveUpdateSettings.Page = {
        LiveUpdateSettings(context.applicationContext).open()
    },
) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "post" -> {
                val spec = LiveUpdateSpec.fromArguments(call.arguments)
                if (spec == null) {
                    result.error("invalid_spec", "the Live Update is missing a field", null)
                    return
                }
                result.success(notifier.post(spec).wire)
            }

            "cancel" -> {
                val key = call.arguments as? String
                if (key == null) {
                    result.error("invalid_key", "cancel needs the notification key", null)
                    return
                }
                notifier.cancel(key)
                result.success(null)
            }

            "availability" -> result.success(notifier.availability().wire)

            "openSettings" -> result.success(openSettings().wire)

            "observer" -> result.success(
                observer()?.let { mapOf("lat" to it.lat, "lng" to it.lng) },
            )

            else -> result.notImplemented()
        }
    }

    companion object {
        const val NAME = "com.exptech.dpip/live_update"
    }
}
