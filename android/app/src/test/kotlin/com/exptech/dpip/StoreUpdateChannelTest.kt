package com.exptech.dpip

import android.content.Context
import android.os.Looper
import androidx.test.core.app.ApplicationProvider
import com.google.android.play.core.appupdate.testing.FakeAppUpdateManager
import com.google.android.play.core.install.model.InstallErrorCode
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class StoreUpdateChannelTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Test
    fun availableUpdateReturnsOnlyPlayVersionCode() {
        val manager = FakeAppUpdateManager(context)
        manager.setUpdateAvailable(426000299)
        val result = invoke(manager)
        assertTrue(result.completed)
        assertEquals(mapOf("versionCode" to 426000299), result.value)
        assertNull(result.errorCode)
    }

    @Test
    fun noAvailableUpdateReturnsNull() {
        val manager = FakeAppUpdateManager(context)
        manager.setUpdateNotAvailable()
        val result = invoke(manager)
        assertTrue(result.completed)
        assertNull(result.value)
        assertNull(result.errorCode)
    }

    @Test
    fun playThatCannotServeThisInstallIsNoUpdate() {
        for (code in listOf(
            InstallErrorCode.ERROR_APP_NOT_OWNED,
            InstallErrorCode.ERROR_API_NOT_AVAILABLE,
            InstallErrorCode.ERROR_PLAY_STORE_NOT_FOUND,
        )) {
            val manager = FakeAppUpdateManager(context)
            manager.setInstallErrorCode(code)
            val result = invoke(manager)
            assertEquals("$code", "store_unavailable", result.errorCode)
            assertEquals("$code", code, result.errorDetails)
        }
    }

    @Test
    fun playFailureIsAnErrorNotNoUpdate() {
        val manager = FakeAppUpdateManager(context)
        manager.setInstallErrorCode(InstallErrorCode.ERROR_INTERNAL_ERROR)
        val result = invoke(manager)
        assertEquals("store_update_failed", result.errorCode)
        assertEquals(InstallErrorCode.ERROR_INTERNAL_ERROR, result.errorDetails)
    }

    @Test
    fun unknownMethodIsNotImplemented() {
        val result = Reply()
        StoreUpdateChannel(FakeAppUpdateManager(context))
            .onMethodCall(MethodCall("unknown", null), result)
        assertTrue(result.notImplemented)
    }

    private fun invoke(manager: FakeAppUpdateManager): Reply {
        val result = Reply()
        StoreUpdateChannel(manager).onMethodCall(MethodCall("getAvailableUpdate", null), result)
        shadowOf(Looper.getMainLooper()).idle()
        return result
    }

    private class Reply : MethodChannel.Result {
        var completed = false
        var value: Any? = null
        var errorCode: String? = null
        var errorDetails: Any? = null
        var notImplemented = false

        override fun success(result: Any?) {
            completed = true
            value = result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            completed = true
            this.errorCode = errorCode
            this.errorDetails = errorDetails
        }

        override fun notImplemented() {
            completed = true
            notImplemented = true
        }
    }
}
