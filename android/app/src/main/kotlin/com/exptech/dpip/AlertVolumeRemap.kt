package com.exptech.dpip

import android.content.Context
import android.content.Intent
import android.os.Bundle
import org.json.JSONObject

/**
 * Moves a push to the channel this device's volume choice asks for, by
 * rewriting the channel the push names before anything reads it.
 *
 * The server cannot do it: alerts go to shared topics, so one push reaches
 * every device whatever each chose. Each alert channel with a volume choice
 * has a twin on the other volume (`NotificationChannels.volumeTwins` in Dart),
 * and a push for `eew-important-v2` from a device that chose the notification
 * volume has to become a push for `eew-important-v2.notify`. Likewise a push
 * for a channel an older build created on the wrong volume, which this
 * install has replaced (`NotificationChannels.replacementOf` in Dart): it has
 * to become a push for the replacement, since the channel it names is gone.
 * [DpipFcmService] [apply]s this to every FCM intent before
 * awesome_notifications_fcm sees it.
 *
 * A push names its channel in up to four places, each read by someone:
 *
 * - [CHANNEL_ID] and [CHANNEL_ID_LEGACY]: FCM's `android_channel_id`.
 *   firebase-messaging 25.1.0 reads it as `gcm.n.android_channel_id`, and
 *   falls back to the same key under the old `gcm.notification.` prefix
 *   (`Constants.MessageNotificationKeys.CHANNEL`, `NotificationParams.keyWithOldPrefix`).
 *   awesome turns it into the model's `channelKey`
 *   (`FcmNotificationBuilder.extractFcmNotificationIntoAwesome`), and Google
 *   Play services renders against it when it proxies a push.
 * - [CONTENT]: awesome's own model, as the JSON string the producer packs into
 *   `data.content`; its `channelKey` is deep-merged with the one above.
 * - [FLAT_CHANNEL]: the flat data contract's `data.channel`, which Dart's
 *   `contentFromData` reads first for a data-only push.
 *
 * Each is rewritten on its own, and only when present, so the four always
 * agree after a rewrite if they agreed before.
 *
 * **A push is never lost to this.** An unknown channel, no choice stored, a
 * `content` that is not a JSON object, or any failure at all leaves the push
 * exactly as it arrived: [rewrite] answers null and the caller hands the
 * original on. The worst a fault here can do is play an alert on the volume
 * it would have played on before this existed — except for a replaced
 * channel, which no longer exists: awesome refuses a push left on it, rather
 * than create it again. That is why its route is held to fewer conditions
 * than a twin's ([AlertVolumeRoutes.target]).
 */
object AlertVolumeRemap {
    const val CHANNEL_ID = "gcm.n.android_channel_id"
    const val CHANNEL_ID_LEGACY = "gcm.notification.android_channel_id"
    const val CONTENT = "content"
    const val CONTENT_CHANNEL_KEY = "channelKey"
    const val FLAT_CHANNEL = "channel"

    private val channelKeys = listOf(CHANNEL_ID, CHANNEL_ID_LEGACY, FLAT_CHANNEL)

    /**
     * Moves [intent] to the channels [AlertVolumeRoutes] holds for this
     * device, in place — what [DpipFcmService] does to every push.
     *
     * Never throws, and leaves [intent] exactly as it came on any failure.
     */
    fun apply(context: Context, intent: Intent) {
        try {
            val extras = intent.extras ?: return
            if (!namesAChannel(extras)) return
            val routes = AlertVolumeRoutes(context)
            val rewritten = rewrite(extras) { channel ->
                // Per channel, so one failed lookup costs only its own field —
                // before the first unlock, say, when the file cannot be read.
                try {
                    routes.target(channel)
                } catch (_: Exception) {
                    null
                }
            } ?: return
            intent.replaceExtras(rewritten)
        } catch (error: Exception) {
            // Reading the intent's extras, say. The push goes on as it came.
            NativeLogs.open(context).record(
                NativeLogLevel.WARNING,
                "push",
                "volume choice not applied: ${error.javaClass.simpleName}",
            )
        }
    }

    /**
     * Whether [extras] names a channel anywhere this rewrites — so a push that
     * names none (the daily ping, a token refresh) costs no storage read.
     */
    fun namesAChannel(extras: Bundle): Boolean =
        channelKeys.any { extras.containsKey(it) } || extras.containsKey(CONTENT)

    /**
     * A copy of [extras] with each channel it names replaced by [route]'s
     * answer for it, or null when nothing changes or anything fails.
     *
     * [route] answers the channel a push for its argument should go to, or
     * null to leave it. [extras] itself is never modified.
     */
    fun rewrite(extras: Bundle, route: (String) -> String?): Bundle? =
        try {
            rewriteOrThrow(extras, route)
        } catch (_: Exception) {
            null
        }

    private fun rewriteOrThrow(extras: Bundle, route: (String) -> String?): Bundle? {
        val changes = LinkedHashMap<String, String>()
        for (key in channelKeys) {
            val channel = extras.getString(key) ?: continue
            val target = route(channel) ?: continue
            if (target != channel) changes[key] = target
        }

        val content = extras.getString(CONTENT)
        if (content != null) {
            // A `content` that is not a JSON object is left to awesome to
            // reject as it always has — and so is the rest of the push, so a
            // channel id is never moved while the model beside it is not.
            val json = JSONObject(content)
            val channel = json.opt(CONTENT_CHANNEL_KEY) as? String
            val target = channel?.let(route)
            if (target != null && target != channel) {
                json.put(CONTENT_CHANNEL_KEY, target)
                changes[CONTENT] = json.toString()
            }
        }

        if (changes.isEmpty()) return null
        return Bundle(extras).apply {
            for ((key, value) in changes) putString(key, value)
        }
    }
}
