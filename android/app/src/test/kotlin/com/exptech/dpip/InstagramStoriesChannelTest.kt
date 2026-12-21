package com.exptech.dpip

import android.app.AlarmManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.awt.image.BufferedImage
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.time.Duration
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.TimeUnit
import javax.imageio.ImageIO
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.assertThrows
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLog
import org.robolectric.shadows.ShadowSystemClock

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class InstagramStoriesChannelTest {
    private val app = ApplicationProvider.getApplicationContext<Context>()
    private val worker = ScheduledThreadPoolExecutor(1)
    private val alarms get() = shadowOf(app.getSystemService(AlarmManager::class.java))
    private var failScheduling = false
    private var failRevocation = false
    private val revocations = mutableListOf<Pair<Uri, Int>>()
    private val context = object : ContextWrapper(app) {
        override fun getSystemService(name: String): Any? =
            if (failScheduling && name == Context.ALARM_SERVICE) null else super.getSystemService(name)

        override fun revokeUriPermission(uri: Uri, modeFlags: Int) {
            revocations += uri to modeFlags
            if (failRevocation) throw SecurityException("Simulated cleanup failure")
        }
    }
    private val directory = File(app.cacheDir, "instagram-stories")
    private val authority = "${app.packageName}.instagram-stories"
    private val sticker by lazy { png(1080, 1350) }
    private val background by lazy { png(1080, 1920) }

    private fun png(width: Int, height: Int): ByteArray = ByteArrayOutputStream().use {
        check(ImageIO.write(BufferedImage(width, height, BufferedImage.TYPE_INT_ARGB), "png", it))
        it.toByteArray()
    }

    @Before
    fun attachProvider() {
        // Robolectric gives each test a new cache root but retains FileProvider's
        // static path cache. Attach the manifest provider before generating URIs.
        checkNotNull(app.contentResolver.acquireContentProviderClient(authority)).close()
    }

    @After
    fun stopWorker() {
        worker.shutdownNow()
    }

    @Test
    fun productionManifestEnablesPrivateStoriesComponents() {
        assertTrue(InstagramStoriesChannel.isEnabled(app))
        val provider = requireNotNull(app.packageManager.resolveContentProvider(authority, 0))
        assertFalse(provider.exported)
        assertTrue(provider.grantUriPermissions)
        val receiver = app.packageManager.getReceiverInfo(
            ComponentName(app, InstagramStoryExpiryReceiver::class.java), 0,
        )
        assertTrue(receiver.enabled)
        assertFalse(receiver.exported)
    }

    @Test
    fun backgroundUsesPngDataAndAnActivityReadGrant() {
        installReceiver()
        val (intent, uri) = share("background")
        assertEquals(uri, intent.data)
        assertEquals(READ, intent.flags)
        assertFalse(intent.hasExtra("interactive_asset_uri"))
        assertFalse(intent.hasExtra("top_background_color"))
        assertFalse(intent.hasExtra("bottom_background_color"))
        assertPng(uri, background)
    }

    @Test
    fun stickersUseTheSameUriInTheExtraAndActivityGrantWithIosColors() {
        installReceiver()
        var previous: Uri? = null
        for ((dark, top, bottom) in listOf(
            Triple(false, "#E8F1FB", "#CBDFF2"),
            Triple(true, "#1B2635", "#101722"),
        )) {
            val (intent, uri) = share("sticker", dark)
            assertNull(intent.data)
            assertEquals(READ, intent.flags)
            assertEquals(uri, intent.clipData?.getItemAt(0)?.uri)
            assertEquals(top, intent.getStringExtra("top_background_color"))
            assertEquals(bottom, intent.getStringExtra("bottom_background_color"))
            assertNotEquals(previous, uri)
            previous?.let { assertPng(it) }
            assertPng(uri)
            previous = uri
        }
    }

    @Test
    fun availabilityResolvesOnlyInstagramWithoutWritingOrGranting() {
        installReceiver("com.example.other")
        val channel = channel { error("Unexpected launch") }
        for (mode in listOf("sticker", "background")) {
            assertEquals(false, invoke(channel, MethodCall("isAvailable", mode)).outcome)
        }

        installReceiver()
        for (mode in listOf("sticker", "background")) {
            assertEquals(true, invoke(channel, MethodCall("isAvailable", mode)).outcome)
        }
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun anotherPackageCannotReceiveAnInstagramShare() {
        installReceiver("com.example.other")
        val channel = channel { error("Unexpected launch") }
        assertEquals("instagram_unavailable", call(channel).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun refusedLaunchRevokesItsGrantAndOnlyDeletesItsOwnFile() {
        installReceiver()
        val (_, previous) = share("sticker")
        val channel = channel { throw SecurityException() }
        assertEquals("launch_failed", call(channel, "sticker").outcome)
        assertEquals(1, revocations.size)
        assertNotEquals(previous, revocations.single().first)
        assertEquals(1, directory.listFiles()!!.size)
        assertPng(previous)
    }

    @Test
    fun activityDisappearingAfterResolutionIsUnavailable() {
        installReceiver()
        var attempted = false
        val channel = channel {
            attempted = true
            throw ActivityNotFoundException()
        }
        assertEquals("instagram_unavailable", call(channel, "background").outcome)
        assertTrue(attempted)
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun malformedArgumentsDoNotOpenInstagramOrCreateFiles() {
        val channel = channel { error("Unexpected launch") }
        val invalid = listOf(
            null, "not a map", arguments("unknown"),
            arguments("sticker") + ("png" to byteArrayOf(1)),
            arguments("sticker") + ("png" to background),
            arguments("sticker") + ("png" to sticker.copyOf(sticker.size - 1)),
            arguments("sticker") + ("png" to sticker.copyOf().apply { this[32] = (this[32].toInt() xor 1).toByte() }),
            arguments("sticker") + ("png" to ByteArray(16 * 1024 * 1024 + 1)),
            arguments("sticker") + ("dark" to "true"),
        )
        for (args in invalid) {
            assertEquals("invalid_args", invoke(channel, MethodCall("preparePng", args)).outcome)
        }
        assertEquals("notImplemented", invoke(channel, MethodCall("other", null)).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun cacheWriteFailureDoesNotLaunchOrGrantAccess() {
        installReceiver()
        directory.writeText("blocking the cache directory")
        val channel = channel { error("Unexpected launch") }
        assertEquals("launch_failed", call(channel).outcome)
        assertEquals("blocking the cache directory", directory.readText())
    }

    @Test
    fun cacheCapacityProtectsPendingImportsUntilExpiry() {
        installReceiver()
        var launches = 0
        val channel = channel { launches++ }
        repeat(8) { assertEquals(true, call(channel, "sticker").outcome) }
        assertEquals("launch_failed", call(channel, "sticker").outcome)
        assertEquals(8, launches)
        assertEquals(8, directory.listFiles()!!.size)
        ShadowSystemClock.advanceBy(Duration.ofMinutes(5))

        assertEquals(true, call(channel, "sticker").outcome)
        assertEquals(8, revocations.size)
        assertEquals(1, directory.listFiles()!!.size)
    }

    @Test
    fun startupSweepsExpiredSharesAndLeavesOtherCacheDirectoriesAlone() {
        installReceiver()
        val (_, uri) = share("sticker")
        val file = directory.listFiles()!!.single()
        ShadowSystemClock.advanceBy(Duration.ofMinutes(5))
        val unrelated = File(directory, "unrelated.png").apply { writeBytes(sticker) }
        assertThrows(FileNotFoundException::class.java) { app.contentResolver.openInputStream(uri) }

        channel { error("Unexpected launch") }
        drain()

        assertFalse(file.exists())
        assertTrue(unrelated.exists())
        assertEquals(listOf(uri to READ), revocations)
    }

    @Test
    fun concurrentPreparationAndAStaleActivityCannotLaunch() {
        installReceiver()
        var foreground = true
        val channel = channel(canLaunch = { foreground }) { error("Unexpected launch") }
        val first = Reply().also { channel.onMethodCall(MethodCall("preparePng", arguments("sticker")), it) }
        val second = Reply().also { channel.onMethodCall(MethodCall("preparePng", arguments("sticker")), it) }
        assertEquals("launch_failed", second.outcome)
        drain()
        val token = first.outcome as String
        foreground = false
        assertEquals(false, invoke(channel, MethodCall("sharePng", token)).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
        assertEquals(false, invoke(channel, MethodCall("sharePng", token)).outcome)
    }

    @Test
    fun detachWhilePreparingDiscardsTheImageWithoutLaunching() {
        installReceiver()
        val channel = channel { error("Unexpected launch") }
        val reply = Reply()
        channel.onMethodCall(MethodCall("preparePng", arguments("sticker")), reply)
        channel.detach()
        drain()
        assertNull(reply.outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun failedRevocationStillRemovesTheFileAndAllowsAnotherShare() {
        installReceiver()
        failRevocation = true
        val channel = channel { throw SecurityException("Simulated launch failure") }
        assertEquals("launch_failed", call(channel).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
        assertEquals(1, worker.queue.size)
        failRevocation = false
        assertPng(share("sticker").second)
    }

    @Test
    fun wallClockJumpsDoNotChangeTheLifetime() {
        installReceiver()
        val (_, uri) = share("sticker")
        val start = SystemClock.elapsedRealtime()
        val asset = directory.listFiles()!!.single()
        val wall = System.currentTimeMillis()
        for (jump in listOf(Duration.ofDays(1), Duration.ofDays(-1))) {
            // Moving the persisted timestamp in the opposite direction models
            // the same age error as a wall-clock jump with elapsed time fixed.
            asset.walk().forEach { assertTrue(it.setLastModified(wall - jump.toMillis())) }
            assertEquals(start, SystemClock.elapsedRealtime())
            assertPng(uri)
        }
    }

    @Test
    fun providerRejectsNewOpensAtElapsedDeadlineEvenWhenCleanupHasNotRun() {
        installReceiver()
        val (_, uri) = share("sticker")
        val asset = directory.listFiles()!!.single()
        val open = app.contentResolver.openFileDescriptor(uri, "r")!!
        ShadowSystemClock.advanceBy(Duration.ofMillis(299_999))
        assertPng(uri)
        ShadowSystemClock.advanceBy(Duration.ofMillis(1))
        assertTrue(asset.exists())
        assertThrows(FileNotFoundException::class.java) { app.contentResolver.openFileDescriptor(uri, "r") }
        assertArrayEquals(sticker, ParcelFileDescriptor.AutoCloseInputStream(open).use { it.readBytes() })
    }

    @Test
    fun cancelingOnlyTheAlarmPreservesTheTokenButDoesNotExtendAccess() {
        installReceiver()
        val (_, uri) = share("sticker")
        val manager = app.getSystemService(AlarmManager::class.java)!!
        val operation = checkNotNull(alarms.nextScheduledAlarm?.operation)
        manager.cancel(operation)
        assertTrue(alarms.scheduledAlarms.isEmpty())

        // Alarm removal is not PendingIntent cancellation. The elapsed
        // deadline still constrains the surviving token after reattachment.
        channel { error("Unexpected launch") }
        drain()
        assertPng(uri)
        ShadowSystemClock.advanceBy(Duration.ofMinutes(5))
        assertThrows(FileNotFoundException::class.java) { app.contentResolver.openInputStream(uri) }
        channel { error("Unexpected launch") }
        drain()
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun deepSleepExpiresThePendingTokenWithoutAdvancingUptime() {
        installReceiver()
        val channel = channel { error("Unexpected launch") }
        val token = invoke(channel, MethodCall("preparePng", arguments("sticker"))).outcome
        val start = SystemClock.uptimeMillis()
        ShadowSystemClock.simulateDeepSleep(Duration.ofMinutes(5))
        assertEquals(start, SystemClock.uptimeMillis())
        assertEquals(false, invoke(channel, MethodCall("sharePng", token)).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun sameBootRecoveryKeepsAccessButLossOfBootScopedAlarmTokenFailsClosed() {
        installReceiver()
        val (_, uri) = share("sticker")
        val alarm = checkNotNull(alarms.nextScheduledAlarm)
        channel { error("Unexpected launch") }
        drain()
        val provider = InstagramStoryProvider()
        val info = app.packageManager.resolveContentProvider(authority, PackageManager.GET_META_DATA)!!
        provider.attachInfo(app, info)
        ParcelFileDescriptor.AutoCloseInputStream(provider.openFile(uri, "r")).use {
            assertArrayEquals(sticker, it.readBytes())
        }
        // The disk and elapsed timestamp can coincide after a reboot. The
        // platform alarm and its PendingIntent do not survive that reboot.
        checkNotNull(alarm.operation).cancel()
        assertThrows(FileNotFoundException::class.java) { provider.openFile(uri, "r") }
        channel { error("Unexpected launch") }
        drain()
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun corruptOrMissingMetadataAndPartialOrLegacyAssetsAreRejected() {
        installReceiver()
        for (corrupt in listOf<(File) -> Unit>(
            { File(it, "expiry").delete() },
            { File(it, "expiry").writeText("unparseable") },
            { File(it, "expiry").writeBytes(File(it, "expiry").readBytes().apply { this[3] = 2 }) },
            { File(it, "image.png").writeBytes(sticker.copyOf(45)) },
        )) {
            val (_, uri) = share("sticker")
            corrupt(directory.listFiles()!!.single())
            assertThrows(FileNotFoundException::class.java) { app.contentResolver.openInputStream(uri) }
            channel { error("Unexpected launch") }
            drain()
            assertTrue(directory.listFiles().isNullOrEmpty())
        }
        File(directory, "story-123.png").writeBytes(sticker)
        val legacy = Uri.parse("content://$authority/stories/story-123.png")
        assertThrows(FileNotFoundException::class.java) { app.contentResolver.openInputStream(legacy) }
        File(directory, ".pending-story-" + java.util.UUID.randomUUID()).apply {
            mkdir()
            File(this, "image.png").writeBytes(sticker.copyOf(45))
        }
        channel { error("Unexpected launch") }
        drain()
        assertTrue(directory.listFiles().isNullOrEmpty())
    }

    @Test
    fun schedulingFailureAfterStagingDoesNotPublishAnAsset() {
        installReceiver()
        failScheduling = true
        val channel = channel { error("Unexpected launch") }
        assertEquals("launch_failed", call(channel).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun expiryDeliveryCleansUpAndDoesNotInvalidateAnOpenDescriptor() {
        installReceiver()
        val (_, uri) = share("sticker")
        val alarm = checkNotNull(alarms.nextScheduledAlarm)
        assertEquals(AlarmManager.ELAPSED_REALTIME, alarm.type)
        val open = app.contentResolver.openFileDescriptor(uri, "r")!!
        ShadowSystemClock.advanceBy(Duration.ofMinutes(5))
        checkNotNull(alarm.operation).send()
        shadowOf(Looper.getMainLooper()).idle()
        InstagramStoriesChannel.io.submit {}.get(10, TimeUnit.SECONDS)
        assertFalse(directory.listFiles()!!.any())
        assertArrayEquals(sticker, ParcelFileDescriptor.AutoCloseInputStream(open).use { it.readBytes() })
    }

    @Test
    fun cancelledPreparationAndWriteModesAreRejected() {
        installReceiver()
        val channel = channel { error("Unexpected launch") }
        val token = invoke(channel, MethodCall("preparePng", arguments("sticker"))).outcome
        assertEquals(false, invoke(channel, MethodCall("discardPng", token)).outcome)
        assertEquals(false, invoke(channel, MethodCall("sharePng", token)).outcome)
        assertTrue(directory.listFiles().isNullOrEmpty())
        val (_, uri) = share("sticker")
        val info = app.packageManager.resolveContentProvider(authority, 0)!!
        assertFalse(info.exported)
        assertTrue(info.grantUriPermissions)
        for (mode in listOf("w", "rw", "rwt")) {
            assertThrows(FileNotFoundException::class.java) { app.contentResolver.openFileDescriptor(uri, mode) }
        }
    }

    private fun assertPng(uri: Uri, expected: ByteArray = sticker) {
        assertEquals("content", uri.scheme)
        assertEquals(authority, uri.authority)
        assertEquals("image/png", app.contentResolver.getType(uri))
        assertArrayEquals(expected, app.contentResolver.openInputStream(uri)!!.use { it.readBytes() })
    }

    private fun installReceiver(packageName: String = INSTAGRAM) {
        val manager = shadowOf(app.packageManager)
        val component = ComponentName(packageName, "$packageName.Stories")
        val activity = manager.addActivityIfNotPresent(component)
        activity.exported = true
        manager.addOrUpdateActivity(activity)
        manager.addIntentFilterForActivity(component, IntentFilter(ACTION).apply {
            addCategory(Intent.CATEGORY_DEFAULT)
            addDataType("image/*")
        })
    }

    private fun share(mode: String, dark: Boolean = false): Pair<Intent, Uri> {
        lateinit var sent: Intent
        val channel = channel { sent = it }
        val reply = call(channel, mode, dark)
        assertEquals(
            ShadowLog.getLogsForTag("InstagramStories").lastOrNull()?.throwable?.stackTraceToString(),
            true,
            reply.outcome,
        )
        assertEquals(ACTION, sent.action)
        assertEquals(INSTAGRAM, sent.`package`)
        assertEquals("image/png", sent.type)
        assertEquals("1623967455663952", sent.getStringExtra("source_application"))
        return sent to checkNotNull(sent.data ?: sent.getParcelableExtra("interactive_asset_uri", Uri::class.java))
    }

    private fun arguments(mode: String, dark: Boolean = false): Map<String, Any> =
        mapOf("mode" to mode, "dark" to dark, "png" to if (mode == "background") background else sticker)

    private fun channel(
        canLaunch: () -> Boolean = { true },
        launch: (Intent) -> Unit,
    ) = InstagramStoriesChannel(context, canLaunch, worker, launch)

    private fun call(channel: InstagramStoriesChannel, mode: String = "sticker", dark: Boolean = false): Reply {
        val prepared = invoke(channel, MethodCall("preparePng", arguments(mode, dark)))
        val token = prepared.outcome as? String
        return if (token?.startsWith("story-") == true) {
            invoke(channel, MethodCall("sharePng", token))
        } else {
            prepared
        }
    }

    private fun invoke(channel: InstagramStoriesChannel, call: MethodCall): Reply =
        Reply().also {
            channel.onMethodCall(call, it)
            drain()
        }

    private fun drain() {
        worker.submit {}.get(10, TimeUnit.SECONDS)
        shadowOf(Looper.getMainLooper()).idle()
        worker.submit {}.get(10, TimeUnit.SECONDS)
    }

    private class Reply : MethodChannel.Result {
        var outcome: Any? = null

        override fun success(result: Any?) { outcome = result }
        override fun error(code: String, message: String?, details: Any?) { outcome = code }
        override fun notImplemented() { outcome = "notImplemented" }
    }

    companion object {
        private const val ACTION = "com.instagram.share.ADD_TO_STORY"
        private const val INSTAGRAM = "com.instagram.android"
        private const val READ = Intent.FLAG_GRANT_READ_URI_PERMISSION
    }
}
