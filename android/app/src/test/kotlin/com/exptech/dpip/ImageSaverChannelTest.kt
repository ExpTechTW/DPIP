package com.exptech.dpip

import android.Manifest
import android.app.Application
import android.content.Context
import android.net.Uri
import android.os.Environment
import android.os.Looper
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowEnvironment

/**
 * The API 26–28 save path, whose last step — the gallery scan — answers on a
 * binder thread. Flutter accepts a method-channel reply only on the main
 * thread, so the reply has to be handed over to it whichever thread the
 * scanner answers on.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [26])
class ImageSaverChannelTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Before
    fun storage() {
        shadowOf(context as Application)
            .grantPermissions(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        ShadowEnvironment.setExternalStorageState(Environment.MEDIA_MOUNTED)
    }

    @Test
    fun aScanAnsweredOnAnotherThreadIsRepliedOnTheMainThread() {
        val saved = save("indexed.png", Uri.parse("content://media/external/images/media/1"))
        assertEquals(listOf("success"), saved.reply.outcomes)
        assertTrue(saved.reply.onMainThread)
        assertTrue(saved.file.exists())
    }

    @Test
    fun aScanThatIndexesNothingFailsOnTheMainThreadAndLeavesNoFile() {
        val saved = save("unindexed.png", null)
        assertEquals(listOf("error:save_failed"), saved.reply.outcomes)
        assertTrue(saved.reply.onMainThread)
        assertFalse(saved.file.exists())
    }

    private class Saved(val reply: Reply, val file: File)

    /** Saves [fileName], the scanner answering [uri] from a thread of its own. */
    private fun save(fileName: String, uri: Uri?): Saved {
        var scanned: String? = null
        val channel = ImageSaverChannel(context) { path, _, done ->
            scanned = path
            Thread { done(uri) }.apply {
                start()
                join()
            }
        }
        val reply = Reply()
        channel.onMethodCall(
            MethodCall(
                "save",
                mapOf(
                    "bytes" to byteArrayOf(1, 2, 3),
                    "fileName" to fileName,
                    "mimeType" to "image/png",
                ),
            ),
            reply,
        )
        // The scanner has answered, but nothing may reply from its thread.
        assertTrue(reply.outcomes.isEmpty())
        shadowOf(Looper.getMainLooper()).idle()
        val path = checkNotNull(scanned) { "the gallery was never asked to scan" }
        return Saved(reply, File(path))
    }

    private class Reply : MethodChannel.Result {
        val outcomes = mutableListOf<String>()
        var onMainThread = true

        private fun record(outcome: String) {
            onMainThread = onMainThread && Looper.myLooper() == Looper.getMainLooper()
            outcomes += outcome
        }

        override fun success(result: Any?) = record("success")

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) =
            record("error:$errorCode")

        override fun notImplemented() = record("notImplemented")
    }
}
