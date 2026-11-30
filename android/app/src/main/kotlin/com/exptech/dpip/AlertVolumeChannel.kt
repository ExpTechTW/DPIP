package com.exptech.dpip

import android.annotation.SuppressLint
import android.app.NotificationManager
import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Where each alert channel's pushes go on this device, by the volume the user
 * chose — kept natively, because the push that needs it is handled with no
 * Flutter engine running at all.
 *
 * Dart owns the choice (`AlertVolumes`, a `SettingKey` in the settings table)
 * and works out what it means: for every channel, catalogue key or volume twin,
 * the channel its pushes should go to instead. It hands that table over
 * through [AlertVolumeChannel] whenever the choice changes and on every start,
 * and [DpipFcmService] reads it here for each push, through [target].
 *
 * Its own small SharedPreferences file, replaced whole and committed
 * synchronously: a push can start a fresh process the moment after a write,
 * and must see all of it or none.
 */
class AlertVolumeRoutes(private val context: Context) {
    companion object {
        const val FILE = "dpip_alert_volume_routes"
    }

    private val prefs by lazy { context.getSharedPreferences(FILE, Context.MODE_PRIVATE) }

    /**
     * Replaces every route with [routes]; returns how many there now are.
     *
     * The plain editor rather than KTX's `edit {}`, which drops what `commit`
     * answers: a table that was not written has to reach Dart as an error.
     */
    @SuppressLint("UseKtx")
    fun replace(routes: Map<String, String>): Int {
        val editor = prefs.edit().clear()
        for ((from, to) in routes) editor.putString(from, to)
        check(editor.commit()) { "alert volume routes were not written" }
        return routes.size
    }

    /**
     * The channel a push for [channelId] should go to instead, or null to
     * leave it where it is.
     *
     * Null, as well, whenever moving it could lose the alert or bring back
     * one the user turned off in the system settings: a target that does not
     * exist (its creation failed) or is turned off — a user who sees two
     * channels for one alert may well turn off the one they are not using —
     * and a source that is turned off. The volume choice decides which of two
     * live channels an alert plays on, never whether it plays.
     */
    fun target(channelId: String): String? {
        val to = prefs.getString(channelId, null) ?: return null
        if (to == channelId) return null
        val manager = context.getSystemService(NotificationManager::class.java)
        val target = manager.getNotificationChannel(to) ?: return null
        if (target.importance == NotificationManager.IMPORTANCE_NONE) return null
        val source = manager.getNotificationChannel(channelId)
        if (source != null && source.importance == NotificationManager.IMPORTANCE_NONE) return null
        return to
    }
}

/** Dart's way into [AlertVolumeRoutes]: `setRoutes({routes: {from: to}})`. */
class AlertVolumeChannel(context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val NAME = "com.exptech.dpip/alert_volume"
    }

    private val routes = AlertVolumeRoutes(context)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setRoutes" -> {
                // Read as Any: `argument<Map<*, *>>` casts at the call site
                // and would throw on a list instead of answering an error.
                val raw = call.argument<Any?>("routes") as? Map<*, *>
                val valid = raw?.all { (from, to) ->
                    from is String && from.isNotBlank() && to is String && to.isNotBlank()
                } ?: false
                if (raw == null || !valid) {
                    result.error("invalid_routes", "routes must map channel ids to channel ids", null)
                    return
                }
                val table = raw.entries.associate { (from, to) -> from as String to to as String }
                try {
                    result.success(routes.replace(table))
                } catch (error: IllegalStateException) {
                    result.error("write_failed", error.message, null)
                }
            }

            else -> result.notImplemented()
        }
    }
}
