package com.exptech.dpip.liveupdate

import android.content.Context
import com.exptech.dpip.BgLocationStore
import com.exptech.dpip.ReportHeartbeat

/**
 * Where the Live Update measures the local intensity and the S-wave arrival
 * from: the device's position as the app has stored it.
 *
 * In order:
 * 1. the pinned township's point, while the location is set by hand — the
 *    selected township stands for the device, and the GPS is off;
 * 2. the last point the app reported from any path — the foreground app, the
 *    background reporter, the heartbeat ([BgLocationStore.reported]);
 * 3. the background path's last fix ([BgLocationStore.saveLast]).
 *
 * These are the stores every location path already writes, and the only ones
 * a terminated app's background engine can read without opening Flutter's
 * database or asking the OS for a fix it may not be allowed to take. Null
 * when there is none: the Live Update then shows its local intensity and
 * countdown as unknown rather than inventing a place.
 */
object LiveUpdateObserver {
    data class Point(val lat: Double, val lng: Double)

    fun point(context: Context): Point? {
        ReportHeartbeat.manualPoint(context)?.let { return Point(it.lat, it.lng) }
        BgLocationStore.reported(context)?.let { return Point(it.lat, it.lng) }
        if (BgLocationStore.hasLast(context)) {
            return Point(BgLocationStore.lastLat(context), BgLocationStore.lastLng(context))
        }
        return null
    }
}
