package com.exptech.dpip

import android.content.Intent
import android.os.Bundle
import androidx.lifecycle.Lifecycle
import com.exptech.dpip.widget.WidgetRenderer
import com.exptech.dpip.widget.WidgetSnapshotChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.maplibre.android.MapLibre
import java.io.File

/**
 * Hosts the app's native platform channels. Each capability that replaces a
 * third-party plugin is registered here against the engine's binary messenger.
 */
class MainActivity : FlutterActivity() {
    /**
     * The channel that tells Dart a home-screen Widget was tapped.
     *
     * A **warm** tap arrives through `onNewIntent`, when Dart is long since
     * listening, and is pushed out immediately.
     *
     * A **cold** tap cannot be pushed at all. `configureFlutterEngine` runs
     * before the Dart entrypoint, so an `invokeMethod` from there reaches a
     * channel with no handler on the other side and is dropped — the tap is lost
     * and the app opens on whatever route it would have opened on anyway. So the
     * cold path is a pull instead: `onCreate` records that the Widget started
     * this process, and Dart collects it with `consumeInitialIntent` once its own
     * handler is installed.
     */
    private var widgetHomeChannel: MethodChannel? = null
    private var pendingWidgetHome = false
    private var pendingTrackFilePick: ((String?) -> Unit)? = null
    private var instagramStoriesChannel: MethodChannel? = null
    private var instagramStories: InstagramStoriesChannel? = null
    private var webAuth: WebAuthChannel? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // The maplibre_gl fork's HttpRequestImpl class-init calls
        // MapLibre.getApplicationContext(), which throws unless MapLibre was
        // initialized first — and it runs during automatic plugin registration
        // (inside super.onCreate). Init before the engine attaches or startup
        // dies with ExceptionInInitializerError and stalls on the splash.
        // getInstance is idempotent.
        MapLibre.getInstance(applicationContext)
        // Only a fresh launch. A recreation re-delivers the same launch intent,
        // and a restored activity is not a second tap — without the guard, every
        // recreation after a Widget launch would route Home again.
        pendingWidgetHome = savedInstanceState == null &&
            intent?.action == WidgetRenderer.ACTION_OPEN_HOME
        super.onCreate(savedInstanceState)
        // The same guard: a recreation re-delivers a callback already used.
        if (savedInstanceState == null) webAuth?.onNewIntent(intent)
    }

    override fun onPause() {
        super.onPause()
        webAuth?.onPause()
    }

    override fun onResume() {
        super.onResume()
        webAuth?.onResume()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == WidgetRenderer.ACTION_OPEN_HOME) {
            deliverWidgetHome()
        }
        webAuth?.onNewIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, DeviceInfoChannel.NAME)
            .setMethodCallHandler(DeviceInfoChannel(applicationContext))

        MethodChannel(messenger, StoreUpdateChannel.NAME)
            .setMethodCallHandler(StoreUpdateChannel(applicationContext))

        MethodChannel(messenger, MapCacheChannel.NAME)
            .setMethodCallHandler(MapCacheChannel(applicationContext))

        MethodChannel(messenger, StorageScanChannel.NAME)
            .setMethodCallHandler(StorageScanChannel(applicationContext))

        MethodChannel(messenger, BackgroundLocationChannel.NAME)
            .setMethodCallHandler(
                BackgroundLocationChannel(applicationContext, ::launchTrackFilePicker),
            )
        // On every start and in every mode, independent of the background
        // location grant and of `start` / `stop`; KEEP makes a relaunch free.
        ReportHeartbeat.ensure(applicationContext)

        MethodChannel(messenger, BatteryOptimizationChannel.NAME)
            .setMethodCallHandler(BatteryOptimizationChannel(applicationContext))

        MethodChannel(messenger, PermissionSettingsChannel.NAME)
            .setMethodCallHandler(PermissionSettingsChannel(applicationContext))

        MethodChannel(messenger, UnusedAppRestrictionsChannel.NAME)
            .setMethodCallHandler(UnusedAppRestrictionsChannel(this))

        MethodChannel(messenger, BackgroundExecutionChannel.NAME)
            .setMethodCallHandler(BackgroundExecutionChannel(applicationContext))

        MethodChannel(messenger, SecretStoreChannel.NAME)
            .setMethodCallHandler(SecretStoreChannel(applicationContext))

        // Activity-scoped: the sign-in page opens above this activity, and its
        // answer comes back as this activity's intent.
        webAuth = WebAuthChannel(this).also {
            MethodChannel(messenger, WebAuthChannel.NAME).setMethodCallHandler(it)
        }

        // Activity-scoped: the keep-awake window flag belongs to this window.
        MethodChannel(messenger, ScreenWakeChannel.NAME)
            .setMethodCallHandler(ScreenWakeChannel(this))

        // One instance behind both channels: `isPresent` answers from the
        // sensor lookup the stream itself uses.
        val accelerometer = AccelerometerChannel(applicationContext)
        EventChannel(messenger, AccelerometerChannel.NAME)
            .setStreamHandler(accelerometer)
        MethodChannel(messenger, AccelerometerChannel.PRESENCE_NAME)
            .setMethodCallHandler(accelerometer)

        EventChannel(messenger, NetworkChannel.NAME)
            .setStreamHandler(NetworkChannel(applicationContext))

        MethodChannel(messenger, PlainChannelsChannel.NAME)
            .setMethodCallHandler(PlainChannelsChannel(applicationContext))

        // Where each alert's pushes go by the volume chosen; read back by
        // DpipFcmService, which runs without any engine.
        MethodChannel(messenger, AlertVolumeChannel.NAME)
            .setMethodCallHandler(AlertVolumeChannel(applicationContext))

        MethodChannel(messenger, NativeLogChannel.NAME)
            .setMethodCallHandler(NativeLogChannel(applicationContext))

        // Saving an image into the gallery. Same channel name and protocol as
        // iOS's ImageSaverPlugin.
        MethodChannel(messenger, ImageSaverChannel.NAME)
            .setMethodCallHandler(ImageSaverChannel(applicationContext))

        if (InstagramStoriesChannel.isEnabled(applicationContext)) {
            instagramStories = InstagramStoriesChannel(
                applicationContext,
                canLaunch = {
                    !isFinishing && !isDestroyed && lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
                },
            ) { intent ->
                // The Meta flow uses the calling activity. A result does not
                // acknowledge when Instagram has finished reading the PNG.
                @Suppress("DEPRECATION")
                startActivityForResult(intent, InstagramStoriesChannel.REQUEST_CODE)
            }
            instagramStoriesChannel = MethodChannel(messenger, InstagramStoriesChannel.NAME).apply {
                setMethodCallHandler(instagramStories)
            }
        }

        // The snapshot bridge for the home-screen Widget. Same channel name and
        // protocol as iOS's WidgetSnapshotPlugin, so the Dart writer is one
        // implementation and the platform is the only difference.
        MethodChannel(messenger, WidgetSnapshotChannel.NAME)
            .setMethodCallHandler(WidgetSnapshotChannel(applicationContext))

        widgetHomeChannel = MethodChannel(messenger, WIDGET_HOME_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    // Answered once: a second call is a later launch that this
                    // Widget did not start, and must not route anywhere.
                    METHOD_CONSUME_INITIAL_INTENT -> {
                        result.success(pendingWidgetHome)
                        pendingWidgetHome = false
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        instagramStoriesChannel?.setMethodCallHandler(null)
        instagramStoriesChannel = null
        instagramStories?.detach()
        instagramStories = null
        webAuth = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun deliverWidgetHome() {
        widgetHomeChannel?.invokeMethod(METHOD_OPEN_HOME, null)
    }

    @Suppress("DEPRECATION")
    private fun launchTrackFilePicker(callback: (String?) -> Unit) {
        pendingTrackFilePick?.invoke(null)
        pendingTrackFilePick = callback
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            startActivityForResult(intent, REQUEST_PICK_TRACK_FILE)
        } catch (_: Throwable) {
            pendingTrackFilePick = null
            callback(null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_PICK_TRACK_FILE) {
            val callback = pendingTrackFilePick
            pendingTrackFilePick = null
            val uri = if (resultCode == RESULT_OK) data?.data else null
            if (callback == null) return
            if (uri == null) {
                callback(null)
                return
            }
            val app = applicationContext
            Thread {
                val outPath = try {
                    val temp = File.createTempFile("dpip-track-import-", ".tmp", app.cacheDir)
                    app.contentResolver.openInputStream(uri)?.use { input ->
                        temp.outputStream().use { output -> input.copyTo(output) }
                    }
                    temp.absolutePath
                } catch (_: Throwable) {
                    null
                }
                callback(outPath)
            }.start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    companion object {
        private const val REQUEST_PICK_TRACK_FILE = 41073
        /** The same name `WidgetHomeIntent.channel` uses on the Dart side. */
        const val WIDGET_HOME_CHANNEL = "com.exptech.dpip/widget_home"

        /** Native → Dart: a warm tap, happening now. */
        const val METHOD_OPEN_HOME = "openHome"

        /** Dart → native: did a Widget tap start this process? */
        const val METHOD_CONSUME_INITIAL_INTENT = "consumeInitialIntent"
    }
}
