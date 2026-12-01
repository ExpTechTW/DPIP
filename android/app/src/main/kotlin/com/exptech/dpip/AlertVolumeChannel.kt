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
 * and works out what it means: for every channel, catalogue key, volume twin
 * or replacement, the channel its pushes should go to instead — and for every
 * catalogue channel this install has replaced (`PlainChannels.replacedAmong`),
 * its replacement. It hands both over through [AlertVolumeChannel] whenever
 * the choice changes and on every start, and [DpipFcmService] reads them here
 * for each push, through [target].
 *
 * Its own small SharedPreferences file, replaced whole and committed
 * synchronously: a push can start a fresh process the moment after a write,
 * and must see all of it or none.
 */
class AlertVolumeRoutes(private val context: Context) {
    companion object {
        const val FILE = "dpip_alert_volume_routes"

        /**
         * What a replaced channel's replacement is stored under, beside the
         * routes in the same file — one commit writes both, so a push never
         * reads half of a table. No channel id starts with it.
         */
        const val REPLACED_BY = "replaced-by:"
    }

    private val prefs by lazy { context.getSharedPreferences(FILE, Context.MODE_PRIVATE) }

    /**
     * Replaces every route with [routes], and every replacement with
     * [replacements]; returns how many routes there now are.
     *
     * The plain editor rather than KTX's `edit {}`, which drops what `commit`
     * answers: a table that was not written has to reach Dart as an error.
     */
    @SuppressLint("UseKtx")
    fun replace(routes: Map<String, String>, replacements: Map<String, String> = emptyMap()): Int {
        val editor = prefs.edit().clear()
        for ((from, to) in routes) editor.putString(from, to)
        for ((from, to) in replacements) editor.putString(REPLACED_BY + from, to)
        check(editor.commit()) { "alert volume routes were not written" }
        return routes.size
    }

    /**
     * The channel a push for [channelId] should go to instead, or null to
     * leave it where it is.
     *
     * Its route, unless moving it could lose the alert or bring back one the
     * user turned off in the system settings: a target that does not exist
     * (its creation failed) or is turned off — a user who sees two channels
     * for one alert may well turn off the one they are not using — and a
     * source that is turned off. The volume choice decides which of two live
     * channels an alert plays on, never whether it plays.
     *
     * A replaced channel is the exception, because it is gone, and awesome
     * refuses a push for a channel that does not exist. When its route cannot
     * be taken, it goes to its replacement — turned off or not, and a
     * replacement that is off drops it exactly as the old channel would have.
     * Only a replacement that does not exist leaves it where it is.
     */
    fun target(channelId: String): String? {
        val manager = context.getSystemService(NotificationManager::class.java)
        val to = prefs.getString(channelId, null)
        if (to != null && to != channelId && movable(manager, channelId, to)) return to
        val replacement = prefs.getString(REPLACED_BY + channelId, null) ?: return null
        if (replacement == channelId) return null
        return replacement.takeIf { manager.getNotificationChannel(it) != null }
    }

    private fun movable(manager: NotificationManager, from: String, to: String): Boolean {
        val target = manager.getNotificationChannel(to) ?: return false
        if (target.importance == NotificationManager.IMPORTANCE_NONE) return false
        val source = manager.getNotificationChannel(from)
        return source == null || source.importance != NotificationManager.IMPORTANCE_NONE
    }
}

/**
 * Dart's way into [AlertVolumeRoutes]:
 * `setRoutes({routes: {from: to}, replacements: {replaced: replacement}})`.
 * A Dart side that sends no `replacements` has replaced nothing.
 */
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
                val table = channelMap(call.argument<Any?>("routes"))
                val replacements = if (call.hasArgument("replacements")) {
                    channelMap(call.argument<Any?>("replacements"))
                } else {
                    emptyMap()
                }
                if (table == null || replacements == null) {
                    result.error("invalid_routes", "routes must map channel ids to channel ids", null)
                    return
                }
                try {
                    result.success(routes.replace(table, replacements))
                } catch (error: IllegalStateException) {
                    result.error("write_failed", error.message, null)
                }
            }

            else -> result.notImplemented()
        }
    }

    /** [raw] as channel ids to channel ids, or null when it is anything else. */
    private fun channelMap(raw: Any?): Map<String, String>? {
        val map = raw as? Map<*, *> ?: return null
        val valid = map.all { (from, to) ->
            from is String && from.isNotBlank() && to is String && to.isNotBlank()
        }
        if (!valid) return null
        return map.entries.associate { (from, to) -> from as String to to as String }
    }
}
