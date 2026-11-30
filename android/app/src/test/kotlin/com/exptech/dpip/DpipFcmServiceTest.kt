package com.exptech.dpip

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * The hook the volume choice hangs on: [DpipFcmService] is the one service FCM
 * delivers to, and the awesome_notifications_fcm internals it overrides are
 * still there.
 *
 * Reflection by name rather than a reference, on purpose: this is the test
 * that has to fail — not stop compiling — when a plugin upgrade moves the
 * class or the method, and say which one.
 */
@RunWith(RobolectricTestRunner::class)
class DpipFcmServiceTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Test
    fun `FCM delivers to ours, and the plugin's own service is gone`() {
        val intent = Intent("com.google.firebase.MESSAGING_EVENT").setPackage(context.packageName)
        val services = context.packageManager.queryIntentServices(intent, PackageManager.MATCH_ALL)
        val names = services.map { it.serviceInfo.name }

        assertTrue(names.toString(), "com.exptech.dpip.DpipFcmService" in names)
        assertFalse(names.toString(), "me.carda.awesome_notifications_fcm.DartFcmService" in names)
        // Beside it, only firebase-messaging's own fallback, which its library
        // manifest registers at priority -500 so that any app service wins —
        // exactly as it stood beside the plugin's.
        for (other in services.filter { it.serviceInfo.name != "com.exptech.dpip.DpipFcmService" }) {
            assertEquals(
                "com.google.firebase.messaging.FirebaseMessagingService",
                other.serviceInfo.name,
            )
            assertTrue(other.priority < 0)
        }
        // What firebase-messaging's ServiceStarter starts: the best match.
        assertEquals(
            "com.exptech.dpip.DpipFcmService",
            context.packageManager.resolveService(intent, 0)?.serviceInfo?.name,
        )
        val service = services.single { it.serviceInfo.name == "com.exptech.dpip.DpipFcmService" }
        // The plugin's own attributes, kept.
        assertFalse(service.serviceInfo.exported)
        assertTrue(service.serviceInfo.directBootAware)
    }

    @Test
    fun `it overrides the plugin's handleIntent, which still overrides firebase's`() {
        val ours = Class.forName("com.exptech.dpip.DpipFcmService")
        val plugin = Class.forName("me.carda.awesome_notifications_fcm.DartFcmService")
        val awesome = Class.forName("me.carda.awesome_notifications_fcm.core.services.AwesomeFcmService")
        val firebase = Class.forName("com.google.firebase.messaging.FirebaseMessagingService")

        assertEquals(plugin, ours.superclass)
        assertTrue(firebase.isAssignableFrom(awesome) && awesome.isAssignableFrom(plugin))
        // awesome takes every message through handleIntent (AndroidAwnFcmCore
        // 0.12.0); were that to move, this override would see nothing.
        assertNotNull(awesome.getDeclaredMethod("handleIntent", Intent::class.java))
        assertNotNull(ours.getDeclaredMethod("handleIntent", Intent::class.java))
    }
}
