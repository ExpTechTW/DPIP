package com.exptech.dpip.enginechannels

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap

/**
 * The app's method channels that must exist on **every** engine, keyed by
 * channel name.
 *
 * Filled by the app module in `Application.onCreate`, which Android runs before
 * any service or activity of the process — so before awesome_notifications_fcm
 * can start the background engine a push is handled on.
 */
object EngineChannels {
    private val handlers =
        ConcurrentHashMap<String, (Context) -> MethodChannel.MethodCallHandler>()

    /** Attaches the handler [create] makes to [name] on every engine from now on. */
    fun register(name: String, create: (Context) -> MethodChannel.MethodCallHandler) {
        handlers[name] = create
    }

    internal fun registered(): Map<String, (Context) -> MethodChannel.MethodCallHandler> =
        HashMap(handlers)
}

/** Attaches every [EngineChannels] entry to the engine it is registered on. */
class EngineChannelsPlugin : FlutterPlugin {
    private val channels = mutableListOf<MethodChannel>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        for ((name, create) in EngineChannels.registered()) {
            val channel = MethodChannel(binding.binaryMessenger, name)
            channel.setMethodCallHandler(create(binding.applicationContext))
            channels += channel
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channels.forEach { it.setMethodCallHandler(null) }
        channels.clear()
    }
}
