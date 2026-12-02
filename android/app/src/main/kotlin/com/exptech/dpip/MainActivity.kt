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
    private var instagramStoriesChannel: MethodChannel? = null
    private var instagramStories: InstagramStoriesChannel? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // The maplibre_gl fork's HttpRequestImpl class-init calls
        // MapLibre.getApplicationContext(), which throws unless MapLibre was
        // initialized first — and it runs during automatic plugin registration
        // (inside super.onCreate). Init before the engine attaches or startup
        // dies with ExceptionInInitializerError and stalls on the splash.
        // getInstance is idempotent; MapSnapshotChannel re-inits later.
        MapLibre.getInstance(applicationContext)
        // Only a fresh launch. A recreation re-delivers the same launch intent,
        // and a restored activity is not a second tap — without the guard, every
        // recreation after a Widget launch would route Home again.
        pendingWidgetHome = savedInstanceState == null &&
            intent?.action == WidgetRenderer.ACTION_OPEN_HOME
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == WidgetRenderer.ACTION_OPEN_HOME) {
            deliverWidgetHome()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, DeviceInfoChannel.NAME)
            .setMethodCallHandler(DeviceInfoChannel(applicationContext))

        MethodChannel(messenger, StoreUpdateChannel.NAME)
            .setMethodCallHandler(StoreUpdateChannel(applicationContext))

        MethodChannel(messenger, MapSnapshotChannel.NAME)
            .setMethodCallHandler(MapSnapshotChannel(applicationContext))

        MethodChannel(messenger, MapCacheChannel.NAME)
            .setMethodCallHandler(MapCacheChannel(applicationContext))

        MethodChannel(messenger, StorageScanChannel.NAME)
            .setMethodCallHandler(StorageScanChannel(applicationContext))

        MethodChannel(messenger, BackgroundLocationChannel.NAME)
            .setMethodCallHandler(BackgroundLocationChannel(applicationContext))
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

        // Activity-scoped: the keep-awake window flag belongs to this window.
        MethodChannel(messenger, ScreenWakeChannel.NAME)
            .setMethodCallHandler(ScreenWakeChannel(this))

        EventChannel(messenger, CompassChannel.NAME)
            .setStreamHandler(CompassChannel(applicationContext))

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
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun deliverWidgetHome() {
        widgetHomeChannel?.invokeMethod(METHOD_OPEN_HOME, null)
    }

    companion object {
        /** The same name `WidgetHomeIntent.channel` uses on the Dart side. */
        const val WIDGET_HOME_CHANNEL = "com.exptech.dpip/widget_home"

        /** Native → Dart: a warm tap, happening now. */
        const val METHOD_OPEN_HOME = "openHome"

        /** Dart → native: did a Widget tap start this process? */
        const val METHOD_CONSUME_INITIAL_INTENT = "consumeInitialIntent"
    }
}
