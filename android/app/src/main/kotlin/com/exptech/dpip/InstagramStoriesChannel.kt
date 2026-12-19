package com.exptech.dpip

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.file.Files
import java.nio.file.StandardCopyOption.ATOMIC_MOVE
import java.util.UUID
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.zip.CRC32

private const val TAG = "InstagramStories"
private const val STICKER_PACKAGE = "com.instagram.android"
private const val PNG = "image/png"
private const val PATH_NAME = "stories"
private const val RETENTION_MILLIS = 5 * 60 * 1000L
private const val READ = Intent.FLAG_GRANT_READ_URI_PERMISSION
private const val IMAGE_NAME = "image.png"
private const val EXPIRY_NAME = "expiry"
private const val EXPIRY_VERSION = 1
private const val STAGING_PREFIX = ".pending-"
private const val MAX_PNG_BYTES = 16 * 1024 * 1024
private val assetName = Regex("story-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}")
private val legacyName = Regex("story-[0-9]+\\.png")

private fun Context.storyAuthority() = "$packageName.instagram-stories"
private fun Context.storyDirectory() = File(cacheDir, "instagram-stories")

class InstagramStoryProvider : FileProvider() {
    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        val app = requireNotNull(context)
        val segments = uri.pathSegments
        if (mode != "r" || uri.authority != app.storyAuthority() ||
            segments.size != 3 || segments[0] != PATH_NAME ||
            !assetName.matches(segments[1]) || segments[2] != IMAGE_NAME
        ) {
            throw FileNotFoundException("Unsupported Stories file")
        }
        val asset = File(app.storyDirectory(), segments[1])
        val expiry = readExpiry(asset)
        if (expiry == null || !expiry.isLive(app, asset.name)) {
            throw FileNotFoundException("Stories image expired or unavailable")
        }
        val descriptor = super.openFile(uri, mode)
            ?: throw FileNotFoundException("Stories image unavailable")
        // A new descriptor may only leave the provider within the lifetime,
        // even if the filesystem operation straddled the deadline.
        if (!expiry.isLive(app, asset.name)) {
            descriptor.close()
            throw FileNotFoundException("Stories image expired")
        }
        return descriptor
    }
}

class InstagramStoryExpiryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.data?.lastPathSegment?.takeIf(assetName::matches) ?: return
        val pending = goAsync()
        InstagramStoriesChannel.io.execute {
            try {
                InstagramStoryFiles(context, InstagramStoriesChannel.io).expire(name)
            } finally {
                pending.finish()
            }
        }
    }
}

/** The Dart caller rechecks its route and render generation between prepare and launch. */
internal class InstagramStoriesChannel(
    private val context: Context,
    private val canLaunch: () -> Boolean = { true },
    private val worker: ScheduledExecutorService = io,
    private val launch: (Intent) -> Unit,
) : MethodChannel.MethodCallHandler {
    private enum class Mode(val wireName: String, val height: Int) {
        BACKGROUND("background", 1920),
        STICKER("sticker", 1350);

        companion object {
            fun parse(value: Any?) = entries.firstOrNull { it.wireName == value }
        }
    }

    private data class Prepared(val asset: File, val intent: Intent, val expiry: StoryExpiry)

    private val main = Handler(Looper.getMainLooper())
    private val files = InstagramStoryFiles(context, worker)
    private var attached = true
    private var preparing = false
    private var staged: Prepared? = null

    init {
        worker.execute(files::recover)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (!attached) {
            result.success(null)
            return
        }
        when (call.method) {
            "isAvailable" -> availability(call.arguments, result)
            "preparePng" -> prepare(call.arguments, result)
            "sharePng", "discardPng" -> finish(call, result)
            else -> result.notImplemented()
        }
    }

    fun detach() {
        attached = false
        staged?.let { worker.execute { files.discard(it.asset) } }
        staged = null
    }

    private fun availability(argument: Any?, result: MethodChannel.Result) {
        val mode = Mode.parse(argument) ?: return invalid(result)
        try {
            result.success(canResolve(probeIntent(mode)))
        } catch (error: RuntimeException) {
            Log.w(TAG, "Could not check Instagram Stories availability", error)
            result.success(null)
        }
    }

    private fun prepare(argument: Any?, result: MethodChannel.Result) {
        val args = argument as? Map<*, *>
        val mode = Mode.parse(args?.get("mode"))
        val png = args?.get("png") as? ByteArray
        val dark = args?.get("dark") as? Boolean
        if (mode == null || dark == null || png == null || !hasPngHeader(png, mode.height)) {
            return invalid(result)
        }
        staged?.takeUnless { it.expiry.isLive(context, it.asset.name) }?.let {
            staged = null
            worker.execute { files.discard(it.asset) }
        }
        if (preparing || staged != null) return failed(result)

        preparing = true
        worker.execute {
            try {
                if (!isReportPng(png)) {
                    main.post {
                        preparing = false
                        invalid(result)
                    }
                    return@execute
                }
                if (!canResolve(probeIntent(mode))) throw ActivityNotFoundException()
                val (asset, expiry) = files.write(png)
                val prepared = try {
                    Prepared(asset, shareIntent(mode, files.uri(asset), dark), expiry)
                } catch (error: RuntimeException) {
                    files.discard(asset)
                    throw error
                }
                main.post {
                    preparing = false
                    if (attached && expiry.isLive(context, asset.name)) {
                        staged = prepared
                        result.success(asset.name)
                    } else {
                        worker.execute { files.discard(asset) }
                        result.success(null)
                    }
                }
            } catch (_: ActivityNotFoundException) {
                main.post {
                    preparing = false
                    unavailable(result)
                }
            } catch (error: Exception) {
                Log.w(TAG, "Could not prepare an Instagram Stories image", error)
                main.post {
                    preparing = false
                    failed(result)
                }
            }
        }
    }

    private fun finish(call: MethodCall, result: MethodChannel.Result) {
        val prepared = staged?.takeIf { it.asset.name == call.arguments }
        if (prepared == null) {
            result.success(false)
            return
        }
        staged = null
        if (call.method == "discardPng" ||
            !prepared.expiry.isLive(context, prepared.asset.name) || !canLaunch()
        ) {
            worker.execute { files.discard(prepared.asset) }
            result.success(false)
            return
        }
        var launched = false
        try {
            if (!canResolve(prepared.intent)) throw ActivityNotFoundException()
            if (!prepared.expiry.isLive(context, prepared.asset.name)) {
                result.success(false)
                return
            }
            launch(prepared.intent)
            launched = true
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            unavailable(result)
        } catch (error: RuntimeException) {
            Log.w(TAG, "Could not open Instagram Stories", error)
            failed(result)
        } finally {
            if (!launched) worker.execute { files.discard(prepared.asset) }
        }
    }

    private fun probeIntent(mode: Mode) = storyIntent().apply {
        if (mode == Mode.STICKER) {
            type = PNG
        } else {
            val uri = Uri.Builder().scheme("content").authority(context.storyAuthority())
                .appendPath(PATH_NAME).appendPath("availability.png").build()
            setDataAndType(uri, PNG)
        }
    }

    private fun shareIntent(mode: Mode, uri: Uri, dark: Boolean) = storyIntent().apply {
        putExtra("source_application", META_APP_ID)
        addFlags(READ)
        if (mode == Mode.STICKER) {
            type = PNG
            putExtra("interactive_asset_uri", uri)
            putExtra("top_background_color", if (dark) "#1B2635" else "#E8F1FB")
            putExtra("bottom_background_color", if (dark) "#101722" else "#CBDFF2")
            // A grant attached to the target activity covers ClipData, even
            // though Instagram reads the same URI from its custom extra.
            clipData = ClipData.newRawUri("", uri)
        } else {
            setDataAndType(uri, PNG)
        }
    }

    private fun storyIntent() = Intent(ACTION).setPackage(STICKER_PACKAGE)

    private fun canResolve(intent: Intent) =
        context.packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY) != null

    private fun invalid(result: MethodChannel.Result) =
        result.error("invalid_args", "Expected a supported report PNG and mode", null)

    private fun failed(result: MethodChannel.Result) =
        result.error("launch_failed", "Could not prepare or open the Instagram Stories image", null)

    private fun unavailable(result: MethodChannel.Result) =
        result.error("instagram_unavailable", "Instagram Stories is unavailable", null)

    companion object {
        const val NAME = "com.exptech.dpip/instagram_stories"
        const val REQUEST_CODE = 4103
        private const val ACTION = "com.instagram.share.ADD_TO_STORY"
        private const val META_APP_ID = "1623967455663952"
        internal val io = ScheduledThreadPoolExecutor(1).apply { removeOnCancelPolicy = true }

        fun isEnabled(context: Context): Boolean =
            context.packageManager.resolveContentProvider(context.storyAuthority(), 0)?.enabled == true

        private fun hasPngHeader(png: ByteArray, height: Int): Boolean {
            if (png.size !in 45..MAX_PNG_BYTES) return false
            val header = ByteBuffer.wrap(png)
            return header.long == 0x8950_4E47_0D0A_1A0AuL.toLong() &&
                header.int == 13 && header.int == 0x4948_4452 &&
                header.int == 1080 && header.int == height
        }

        private fun isReportPng(png: ByteArray): Boolean {
            val buffer = ByteBuffer.wrap(png)
            val crc = CRC32()
            var offset = 8
            var hasImageData = false
            while (png.size - offset >= 12) {
                val length = buffer.getInt(offset)
                if (length < 0 || length > png.size - offset - 12) return false
                crc.reset()
                crc.update(png, offset + 4, length + 4)
                if (crc.value.toInt() != buffer.getInt(offset + 8 + length)) return false
                when (buffer.getInt(offset + 4)) {
                    0x4948_4452 -> if (offset != 8) return false // IHDR
                    0x6163_544C -> return false // acTL
                    0x4944_4154 -> hasImageData = true // IDAT
                    0x4945_4E44 -> { // IEND
                        if (length != 0 || offset + 12 != png.size || !hasImageData) return false
                        val image = BitmapFactory.decodeByteArray(png, 0, png.size) ?: return false
                        image.recycle()
                        return true
                    }
                }
                offset += 12 + length
            }
            return false
        }
    }
}

private data class StoryExpiry(val createdAt: Long, val byteCount: Int) {
    fun isLive(context: Context, name: String): Boolean {
        if (!isWithinLifetime()) return false
        val verified = try {
            expiryAlarm(context, name, PendingIntent.FLAG_NO_CREATE) != null
        } catch (error: RuntimeException) {
            Log.w(TAG, "Could not verify an Instagram Stories expiry token", error)
            false
        }
        return verified && isWithinLifetime()
    }

    private fun isWithinLifetime(): Boolean {
        val now = SystemClock.elapsedRealtime()
        return createdAt in 0..now && now - createdAt < RETENTION_MILLIS
    }
}

private fun readExpiry(asset: File): StoryExpiry? = try {
    val metadata = File(asset, EXPIRY_NAME)
    val image = File(asset, IMAGE_NAME)
    if (metadata.length() != 16L || !image.isFile) {
        null
    } else {
        DataInputStream(metadata.inputStream()).use { input ->
            if (input.readInt() != EXPIRY_VERSION) {
                null
            } else {
                val expiry = StoryExpiry(input.readLong(), input.readInt())
                expiry.takeIf { it.byteCount in 45..MAX_PNG_BYTES && image.length() == it.byteCount.toLong() }
            }
        }
    }
} catch (_: IOException) {
    null
}

// AlarmManager holds this system token across app process death and clears its
// alarms on reboot. A persisted Settings.Global.BOOT_COUNT can lag after an
// abrupt reboot. Never recreate the token from disk during recovery.
private fun expiryAlarm(context: Context, name: String, flags: Int): PendingIntent? =
    PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, InstagramStoryExpiryReceiver::class.java)
            .setData(Uri.Builder().scheme("dpip-stories-expiry").appendPath(name).build()),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT or flags,
    )

/** Sharing never evicts a live import to make room for a later tap. Runs on the serial worker. */
private class InstagramStoryFiles(
    private val context: Context,
    private val worker: ScheduledExecutorService,
) {
    private val directory = context.storyDirectory()
    private val deadlines = mutableMapOf<File, ScheduledFuture<*>>()

    fun recover() {
        try {
            cachedAssets().forEach(::sweep)
        } catch (error: IOException) {
            Log.w(TAG, "Could not recover the Instagram Stories cache", error)
        }
    }

    fun write(png: ByteArray): Pair<File, StoryExpiry> {
        if (!directory.isDirectory && !directory.mkdirs()) {
            throw IOException("Could not create the Instagram Stories cache")
        }
        cachedAssets().forEach(::sweep)
        if (cachedAssets().size >= 8) throw IOException("Instagram Stories cache is full")

        val name = "story-${UUID.randomUUID()}"
        val asset = File(directory, name)
        val staging = File(directory, "$STAGING_PREFIX$name")
        if (!staging.mkdir()) throw IOException("Could not stage the Instagram Stories image")
        try {
            FileOutputStream(File(staging, IMAGE_NAME)).use { stream ->
                stream.write(png)
                stream.fd.sync()
            }
            val expiry = StoryExpiry(SystemClock.elapsedRealtime(), png.size)
            FileOutputStream(File(staging, EXPIRY_NAME)).use { stream ->
                val output = DataOutputStream(stream)
                output.writeInt(EXPIRY_VERSION)
                output.writeLong(expiry.createdAt)
                output.writeInt(expiry.byteCount)
                output.flush()
                stream.fd.sync()
            }
            val alarm = checkNotNull(expiryAlarm(context, name, 0))
            checkNotNull(context.getSystemService(AlarmManager::class.java))
                .set(AlarmManager.ELAPSED_REALTIME, expiry.createdAt + RETENTION_MILLIS, alarm)
            // Publish both files together. Unsupported atomic moves fail closed.
            Files.move(staging.toPath(), asset.toPath(), ATOMIC_MOVE)
            return asset to expiry
        } catch (error: Exception) {
            discard(asset)
            discard(staging)
            throw error
        }
    }

    fun uri(asset: File): Uri = FileProvider.getUriForFile(
        context, context.storyAuthority(), if (legacyName.matches(asset.name)) asset else File(asset, IMAGE_NAME),
    )

    fun expire(name: String) = sweep(File(directory, name))

    private fun sweep(asset: File) {
        if (readExpiry(asset)?.isLive(context, asset.name) != true) discard(asset)
    }

    fun discard(asset: File) {
        deadlines.remove(asset)?.cancel(false)
        var retry = false
        if (assetName.matches(asset.name)) {
            try {
                // Cancel the platform token before deleting any files. A failed
                // delete cannot restore access for a discarded handoff.
                expiryAlarm(context, asset.name, PendingIntent.FLAG_NO_CREATE)?.cancel()
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not cancel an Instagram Stories expiry token", error)
                retry = true
            }
        }
        if (!asset.name.startsWith(STAGING_PREFIX)) {
            try {
                context.revokeUriPermission(uri(asset), READ)
            } catch (error: RuntimeException) {
                Log.w(TAG, "Could not revoke an Instagram Stories URI", error)
                retry = true
            }
        }
        if (!asset.deleteRecursively() && asset.exists()) {
            Log.w(TAG, "Could not delete an Instagram Stories cache entry")
            retry = true
        }
        if (retry) deadlines[asset] = worker.schedule({ discard(asset) }, 60_000, TimeUnit.MILLISECONDS)
    }

    private fun cachedAssets(): List<File> {
        if (!directory.exists()) return emptyList()
        return directory.listFiles { file ->
            assetName.matches(file.name) || legacyName.matches(file.name) ||
                assetName.matches(file.name.removePrefix(STAGING_PREFIX))
        }?.toList() ?: throw IOException("Could not list the Instagram Stories cache")
    }
}
