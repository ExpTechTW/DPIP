package com.exptech.dpip

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.os.Bundle
import org.json.JSONObject

/**
 * Gives a push on an alarm-volume channel the alarm category, so that it is
 * allowed to play on that volume at all.
 *
 * Android 16+ devices with the `android.app.restrict_audio_attributes_alarm`
 * flag — a Pixel 9 on Android 17, for one — play a notification on its
 * channel's `USAGE_ALARM` only when its category is `Notification.CATEGORY_ALARM`;
 * any other notification is moved to `USAGE_NOTIFICATION`
 * (`NotificationChannelExtractor.process` in AOSP). The server sends no
 * category, so without this every DPIP alert on an alarm-volume channel —
 * the major alerts by default, and whatever the user moved there — played on
 * the notification volume.
 *
 * The category goes into awesome's own model, `data.content`, as
 * `"category":"Alarm"`: awesome reads it as `NotificationCategory.Alarm`
 * (`NotificationContentModel`, key `Definitions.NOTIFICATION_CATEGORY`) and
 * sets its `rawValue`, `"alarm"`, on the notification. awesome would also make
 * it insistent and uncleable; the build removes that (`AwesomeAlarmFlagsPatch`
 * in android/app/build.gradle.kts).
 *
 * **Which channel.** The one the push will really post to, after
 * [AlertVolumeRemap]: the model's `channelKey`, else FCM's `android_channel_id`.
 * Its usage is read from the system, which holds what this device created —
 * not what the catalogue says it should be — so a replacement of a channel an
 * older version left on the wrong volume gets it exactly when it is really on
 * the alarm volume, like every other channel.
 *
 * **Never in the way of the push.** A category the server set is kept. No
 * `content`, content that is not a JSON object, a channel that does not exist
 * or plays nothing, or any failure at all: the push goes on exactly as it
 * came.
 */
object AlarmCategory {
    const val CATEGORY = "category"

    /** awesome's `NotificationCategory.Alarm`, whose `rawValue` is `Notification.CATEGORY_ALARM`. */
    const val ALARM = "Alarm"

    /** Adds the category to [intent] in place where it belongs. Never throws. */
    fun apply(context: Context, intent: Intent) {
        try {
            val extras = intent.extras ?: return
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            val content = withAlarmCategory(extras) { channel ->
                val created = manager.getNotificationChannel(channel) ?: return@withAlarmCategory null
                if (created.sound == null) return@withAlarmCategory null
                created.audioAttributes?.usage
            } ?: return
            intent.putExtra(AlertVolumeRemap.CONTENT, content)
        } catch (_: Throwable) {
            // The push goes on as it came: on the notification volume, at worst.
        }
    }

    /**
     * [extras]' `content` with `"category":"Alarm"` added, or null to leave the
     * push as it is.
     *
     * [usage] answers the `AudioAttributes` usage a channel plays on, or null
     * when it plays nothing or does not exist.
     */
    fun withAlarmCategory(extras: Bundle, usage: (String) -> Int?): String? =
        try {
            val raw = extras.getString(AlertVolumeRemap.CONTENT)
            if (raw == null) {
                null
            } else {
                val content = JSONObject(raw)
                val channel = content.opt(AlertVolumeRemap.CONTENT_CHANNEL_KEY) as? String
                    ?: extras.getString(AlertVolumeRemap.CHANNEL_ID)
                    ?: extras.getString(AlertVolumeRemap.CHANNEL_ID_LEGACY)
                when {
                    content.has(CATEGORY) && !content.isNull(CATEGORY) -> null
                    channel == null -> null
                    usage(channel) != AudioAttributes.USAGE_ALARM -> null
                    else -> content.put(CATEGORY, ALARM).toString()
                }
            }
        } catch (_: Throwable) {
            null
        }
}
