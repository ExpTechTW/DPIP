package com.exptech.dpip.liveupdate

import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.annotation.RequiresApi

/**
 * Opens the system page where the user turns the Live Update off, or back on
 * — the most specific one this device has. The app has no switch of its own:
 * the system's are the ones that decide, and the ones the backend is told
 * about ([LiveUpdateNotifier.availability]).
 *
 * Which page depends on what is off now:
 *
 * - notifications for the whole app → the app's notification settings, the
 *   only place that turns them back on;
 * - the Live Update's channel blocked → that channel's settings;
 * - otherwise — on, or only promotion off → the app's promotion setting
 *   (`Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS`, Android 16), the
 *   one switch that is about this and nothing else. A device whose Settings
 *   app has no such page falls back to the channel's settings, then the app's
 *   notification settings, then the app's details.
 */
class LiveUpdateSettings(
    private val context: Context,
    private val manager: NotificationManager = context.getSystemService(NotificationManager::class.java),
    private val start: (Intent) -> Unit = { context.startActivity(it) },
) {
    /** The page that was opened, as the Dart side logs it. */
    enum class Page(val wire: String) {
        PROMOTION("promotion"),
        CHANNEL("channel"),
        NOTIFICATIONS("notifications"),
        APP_DETAILS("appDetails"),
        NONE("none"),
    }

    fun open(): Page {
        if (Build.VERSION.SDK_INT < LiveUpdateNotifier.MIN_SDK) return Page.NONE
        val channel = manager.getNotificationChannel(LiveUpdateNotifier.CHANNEL_ID)
        val pages = when {
            !manager.areNotificationsEnabled() -> listOf(Page.NOTIFICATIONS, Page.APP_DETAILS)
            channel?.importance == NotificationManager.IMPORTANCE_NONE ->
                listOf(Page.CHANNEL, Page.NOTIFICATIONS, Page.APP_DETAILS)
            else -> listOfNotNull(
                Page.PROMOTION,
                Page.CHANNEL.takeIf { channel != null },
                Page.NOTIFICATIONS,
                Page.APP_DETAILS,
            )
        }
        return pages.firstOrNull(::tryOpen) ?: Page.NONE
    }

    @RequiresApi(LiveUpdateNotifier.MIN_SDK)
    private fun tryOpen(page: Page): Boolean {
        val intent = intent(page) ?: return false
        return try {
            start(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: ActivityNotFoundException) {
            Log.i(TAG, "no ${page.wire} settings page on this device", e)
            false
        } catch (e: SecurityException) {
            Log.i(TAG, "${page.wire} settings page refused", e)
            false
        }
    }

    @RequiresApi(LiveUpdateNotifier.MIN_SDK)
    private fun intent(page: Page): Intent? = when (page) {
        Page.PROMOTION -> Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        Page.CHANNEL -> Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            .putExtra(Settings.EXTRA_CHANNEL_ID, LiveUpdateNotifier.CHANNEL_ID)
        Page.NOTIFICATIONS -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        Page.APP_DETAILS -> Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:${context.packageName}"),
        )
        Page.NONE -> null
    }

    private companion object {
        const val TAG = "LiveUpdateSettings"
    }
}
