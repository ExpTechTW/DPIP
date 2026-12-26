package com.exptech.dpip

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Where the browser sends the user after the ExpTech sign-in page.
 *
 * It shows nothing. It exists apart from [MainActivity] so that the callback
 * can be brought back with CLEAR_TOP: the Custom Tab sits above MainActivity in
 * the same task, and that is what closes it.
 *
 * Any app can open this URL. The callback is therefore only carried here, and
 * Dart accepts it when its `state` matches the sign-in the user started.
 */
class OAuthCallbackActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent.data?.let { callback ->
            startActivity(
                Intent(this, MainActivity::class.java)
                    .setAction(WebAuthChannel.ACTION_CALLBACK)
                    .putExtra(WebAuthChannel.EXTRA_CALLBACK, callback.toString())
                    .addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    ),
            )
        }
        finish()
    }
}
