package com.exptech.dpip

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.browser.customtabs.CustomTabsIntent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The Android half of `core/platform/web_auth.dart`: shows a sign-in page in a
 * Custom Tab and returns the callback URL it ends on.
 *
 * A Custom Tab does not say when it is closed. What this activity sees is that
 * it comes back to the front: with a callback, [onNewIntent] runs first and
 * answers; without one, [onResume] finds the question still open, which means
 * the user left the page.
 */
class WebAuthChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val NAME = "com.exptech.dpip/web_auth"

        /** Carries the callback URL from [OAuthCallbackActivity]. */
        const val ACTION_CALLBACK = "com.exptech.dpip.OAUTH_CALLBACK"

        /**
         * The URL itself. An extra and never the intent's data: Flutter opens
         * the data of an intent this app sent itself as a route, and the user
         * would come back from signing in to a page that does not exist.
         */
        const val EXTRA_CALLBACK = "com.exptech.dpip.OAUTH_CALLBACK_URL"
    }

    private var waiting: MethodChannel.Result? = null
    private var pageShown = false

    /** A callback nobody was waiting for: the process that asked is gone. */
    private var launchCallback: String? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "authenticate" -> authenticate(call.argument<String>("url"), result)
            "takeLaunchCallback" -> {
                result.success(launchCallback)
                launchCallback = null
            }

            else -> result.notImplemented()
        }
    }

    private fun authenticate(url: String?, result: MethodChannel.Result) {
        if (url == null) {
            result.error("bad_args", null, null)
            return
        }
        if (waiting != null) {
            result.error("busy", null, null)
            return
        }
        try {
            CustomTabsIntent.Builder()
                .setShareState(CustomTabsIntent.SHARE_STATE_OFF)
                .build()
                .launchUrl(activity, Uri.parse(url))
        } catch (_: ActivityNotFoundException) {
            result.error("no_browser", null, null)
            return
        }
        waiting = result
        pageShown = false
    }

    /** Takes the callback out of [intent]; any other intent is left alone. */
    fun onNewIntent(intent: Intent?) {
        if (intent?.action != ACTION_CALLBACK) return
        val callback = intent.getStringExtra(EXTRA_CALLBACK) ?: return
        if (waiting == null) launchCallback = callback else answer(callback)
    }

    fun onPause() {
        if (waiting != null) pageShown = true
    }

    fun onResume() {
        if (pageShown) answer(null)
    }

    private fun answer(callback: String?) {
        pageShown = false
        waiting?.success(callback)
        waiting = null
    }
}
