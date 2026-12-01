package com.exptech.dpip

import android.annotation.SuppressLint
import android.content.Intent
import me.carda.awesome_notifications_fcm.DartFcmService

/**
 * awesome_notifications_fcm's FCM service, with two steps in front of it: the
 * push is moved to the channel this device's volume choice asks for, or to
 * the replacement of a channel an older build left on the wrong volume
 * ([AlertVolumeRemap]), and a push on an alarm-volume channel is given the
 * alarm category Android 16+ needs to play it there ([AlarmCategory]) —
 * both before awesome reads a byte of it.
 *
 * **Why here.** The plugin registers `DartFcmService` for
 * `com.google.firebase.MESSAGING_EVENT`, and its base, `AwesomeFcmService`
 * (AndroidAwnFcmCore 0.12.0), overrides `handleIntent` — firebase-messaging's
 * own entry for every message — so every push this app receives passes
 * through it: notification and data messages alike, in the foreground, in the
 * background and with the process started cold for the push, which is when
 * no Flutter engine exists to ask. AndroidManifest.xml removes the plugin's
 * registration and registers this class with the same filter, so this is the
 * only `MESSAGING_EVENT` service.
 *
 * **What it depends on.** That `handleIntent` stays the one entry for every
 * message and that awesome reads the channel from the intent's extras — both
 * read off the 0.12.0 bytecode (`AwesomeFcmService.handleIntent` →
 * `FcmInterpreter.executeRemoteInstructions` → `intent.getExtras()`). A
 * plugin upgrade has to re-check both; `DpipFcmServiceTest` fails if the
 * method or the class it overrides is gone.
 *
 * **What it cannot reach.** A push Google Play services renders itself, as
 * the app's notification delegate, never reaches any app service. firebase-
 * messaging hands that role to Play services on Android 10+ by default, and
 * Play services proxies a notification only when its priority was lowered on
 * the way (the FCM default, `IF_PRIORITY_LOWERED`); this app's alerts go out
 * at high priority. Such a push plays on the channel the server named — the
 * volume it had before this existed.
 */
// Lint looks for `onNewToken` on this class only. AwesomeFcmService
// implements it, handing each new token to Dart's `onFcmTokenHandle`.
@SuppressLint("MissingFirebaseInstanceTokenRefresh")
class DpipFcmService : DartFcmService() {
    override fun handleIntent(intent: Intent) {
        // The remap is a preference; delivering the alert is not. Whatever
        // escapes it — an Error as much as an Exception — the push still goes
        // to awesome, on the channel it already names.
        try {
            AlertVolumeRemap.apply(applicationContext, intent)
        } catch (_: Throwable) {
        }
        // After the remap, so it reads the channel the push will really post
        // to; and every push, chosen volume or not — the default major alerts
        // are on the alarm volume too.
        try {
            AlarmCategory.apply(applicationContext, intent)
        } catch (_: Throwable) {
        }
        super.handleIntent(intent)
    }
}
