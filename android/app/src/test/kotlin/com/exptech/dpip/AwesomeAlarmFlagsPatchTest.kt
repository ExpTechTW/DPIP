package com.exptech.dpip

import android.app.Notification
import android.content.Context
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * The build-time patch of awesome_notifications (`AwesomeAlarmFlagsPatch` in
 * android/app/build.gradle.kts) is in the classes the app runs: an `Alarm`
 * notification comes out of `NotificationBuilder.setCategoryFlags` with
 * neither `FLAG_INSISTENT` nor `FLAG_NO_CLEAR`, and a `Call` one still gets
 * awesome's own flags — so the method still runs, and only the Alarm case
 * changed.
 *
 * The unit-test classpath is instrumented with the same transform as the APK,
 * so this fails whenever the patch did not apply: the class or the method
 * renamed or gone (the transform would never meet them), or the transform
 * dropped. Reflection by name, so that it fails rather than stops compiling,
 * and says which.
 */
@RunWith(RobolectricTestRunner::class)
class AwesomeAlarmFlagsPatchTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    private val builderClass = Class.forName("me.carda.awesome_notifications.core.builders.NotificationBuilder")
    private val modelClass = Class.forName("me.carda.awesome_notifications.core.models.NotificationModel")
    private val contentClass = Class.forName("me.carda.awesome_notifications.core.models.NotificationContentModel")
    private val categoryClass = Class.forName("me.carda.awesome_notifications.core.enumerators.NotificationCategory")

    /** The flags `setCategoryFlags` leaves on a notification of [category]. */
    private fun flagsFor(category: String?): Int {
        val content = contentClass.getDeclaredConstructor().newInstance()
        contentClass.getField("category").set(
            content,
            category?.let { categoryClass.getField(it).get(null) },
        )
        val model = modelClass.getDeclaredConstructor().newInstance()
        modelClass.getField("content").set(model, content)
        val builder = builderClass.getMethod("getNewBuilder").invoke(null)
        val method = builderClass.getDeclaredMethod(
            "setCategoryFlags",
            Context::class.java,
            modelClass,
            Notification::class.java,
        ).apply { isAccessible = true }

        val notification = Notification()
        method.invoke(builder, context, model, notification)
        return notification.flags
    }

    @Test
    fun `an alarm notification is neither insistent nor uncleable`() {
        val flags = flagsFor("Alarm")
        assertEquals(0, flags and Notification.FLAG_INSISTENT)
        assertEquals(0, flags and Notification.FLAG_NO_CLEAR)
    }

    @Test
    fun `every other category is left to awesome as it was`() {
        // Call is the other case the method handles: it still runs.
        assertEquals(
            Notification.FLAG_INSISTENT or Notification.FLAG_HIGH_PRIORITY or Notification.FLAG_NO_CLEAR,
            flagsFor("Call"),
        )
        assertEquals(0, flagsFor("Event"))
        assertEquals(0, flagsFor(null))
    }
}
