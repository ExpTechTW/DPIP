package com.exptech.dpip.liveupdate

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Hears the user swipe a Live Update away (its delete intent) and remembers
 * it, so no later report of that event brings the notification back.
 */
class LiveUpdateDismissReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_DISMISSED) return
        val key = intent.getStringExtra(EXTRA_KEY) ?: return
        LiveUpdateNotifier.shared(context).dismissed(key)
    }

    companion object {
        const val ACTION_DISMISSED = "com.exptech.dpip.liveupdate.DISMISSED"
        const val EXTRA_KEY = "key"

        /** The delete intent for the Live Update named [key]. */
        fun intent(context: Context, key: String): PendingIntent {
            val intent = Intent(context, LiveUpdateDismissReceiver::class.java)
                .setAction(ACTION_DISMISSED)
                .putExtra(EXTRA_KEY, key)
            return PendingIntent.getBroadcast(
                context,
                LiveUpdateNotifier.notificationId(key),
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
