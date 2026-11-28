package com.exptech.dpip

import android.app.Application
import com.exptech.dpip.enginechannels.EngineChannels
import com.exptech.dpip.liveupdate.LiveUpdateChannel

/**
 * Registers the method channels that must exist on every Flutter engine, not
 * only MainActivity's.
 *
 * `onCreate` runs before any service or activity of the process, so the
 * handlers are in place before awesome_notifications_fcm can start the
 * background engine a push for a terminated app is handled on. Everything
 * else stays in MainActivity, which is where a channel belongs unless a
 * background engine needs it.
 */
class DpipApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        EngineChannels.register(LiveUpdateChannel.NAME) { LiveUpdateChannel(it) }
    }
}
