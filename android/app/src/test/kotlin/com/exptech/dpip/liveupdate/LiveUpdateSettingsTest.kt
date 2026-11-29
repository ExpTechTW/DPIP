package com.exptech.dpip.liveupdate

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.provider.Settings
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** Which system page the "turn it off / on" action lands on, and the fallbacks. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class LiveUpdateSettingsTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private lateinit var manager: NotificationManager
    private val started = mutableListOf<Intent>()
    private val missing = mutableSetOf<String>()

    @Before
    fun setUp() {
        manager = context.getSystemService(NotificationManager::class.java)
        manager.deleteNotificationChannel(LiveUpdateNotifier.CHANNEL_ID)
        shadowOf(manager).setNotificationsEnabled(true)
    }

    private fun settings() = LiveUpdateSettings(context, manager) { intent ->
        if (intent.action in missing) throw ActivityNotFoundException(intent.action)
        started += intent
    }

    private fun channel(importance: Int) = manager.createNotificationChannel(
        NotificationChannel(LiveUpdateNotifier.CHANNEL_ID, "地震速報即時動態", importance),
    )

    @Test
    fun onOpensTheAppsPromotionSetting() {
        assertEquals(LiveUpdateSettings.Page.PROMOTION, settings().open())

        val intent = started.single()
        assertEquals(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS, intent.action)
        assertEquals(context.packageName, intent.getStringExtra(Settings.EXTRA_APP_PACKAGE))
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
    }

    @Test
    fun withoutAPromotionPageTheChannelThenTheAppsNotifications() {
        missing += Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS
        // No Live Update posted yet: there is no channel to open.
        assertEquals(LiveUpdateSettings.Page.NOTIFICATIONS, settings().open())
        assertEquals(Settings.ACTION_APP_NOTIFICATION_SETTINGS, started.last().action)

        channel(NotificationManager.IMPORTANCE_DEFAULT)
        assertEquals(LiveUpdateSettings.Page.CHANNEL, settings().open())
        assertEquals(
            LiveUpdateNotifier.CHANNEL_ID,
            started.last().getStringExtra(Settings.EXTRA_CHANNEL_ID),
        )
    }

    @Test
    fun aBlockedChannelOpensThatChannel() {
        channel(NotificationManager.IMPORTANCE_NONE)

        assertEquals(LiveUpdateSettings.Page.CHANNEL, settings().open())
        assertEquals(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS, started.single().action)
        assertEquals(
            LiveUpdateNotifier.CHANNEL_ID,
            started.single().getStringExtra(Settings.EXTRA_CHANNEL_ID),
        )
    }

    @Test
    fun notificationsOffOpensTheAppsNotificationSwitch() {
        channel(NotificationManager.IMPORTANCE_NONE)
        shadowOf(manager).setNotificationsEnabled(false)

        assertEquals(LiveUpdateSettings.Page.NOTIFICATIONS, settings().open())
        assertEquals(Settings.ACTION_APP_NOTIFICATION_SETTINGS, started.single().action)
    }

    @Test
    fun nothingAtAllEndsAtTheAppsDetailsThenNone() {
        missing += listOf(
            Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS,
            Settings.ACTION_APP_NOTIFICATION_SETTINGS,
        )
        assertEquals(LiveUpdateSettings.Page.APP_DETAILS, settings().open())

        missing += Settings.ACTION_APPLICATION_DETAILS_SETTINGS
        assertEquals(LiveUpdateSettings.Page.NONE, settings().open())
    }
}

/** Below Android 16 there is nothing to open. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class LiveUpdateSettingsBeforeAndroid16Test {
    @Test
    fun opensNothing() {
        val context: Context = ApplicationProvider.getApplicationContext()
        val started = mutableListOf<Intent>()
        val settings = LiveUpdateSettings(context) { started += it }

        assertEquals(LiveUpdateSettings.Page.NONE, settings.open())
        assertTrue(started.isEmpty())
    }
}
