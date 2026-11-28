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
 * - `availability` answers whether one could be drawn right now, without
 *   drawing anything.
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

            "availability" -> result.success(notifier.availability().wire)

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
