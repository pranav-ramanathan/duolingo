package dev.pranavr.senda

import android.Manifest.permission.RECORD_AUDIO
import android.app.Activity
import android.media.AudioManager
import android.os.Bundle
import android.os.Looper
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.time.Duration
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowSpeechRecognizer

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [30], manifest = Config.NONE)
class SpeechChannelTest {
    private val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
    private val main = shadowOf(Looper.getMainLooper())
    private val audio = shadowOf(activity.getSystemService(AudioManager::class.java)!!)
    private val pending = mutableListOf<(String?) -> Unit>()
    private var cancellations = 0
    private val channel = SpeechChannel(activity, Messenger) { _, reply ->
        pending.add(reply)
        val cancel: () -> Unit = { cancellations++ }
        cancel
    }

    @Before fun resume() {
        shadowOf(activity.application).denyPermissions(RECORD_AUDIO)
        channel.resume()
    }

    @After fun close() = channel.dispose()

    private fun grant() = shadowOf(activity.application).grantPermissions(RECORD_AUDIO)
    private fun listen(locale: String = "es-ES") = Replies().also {
        channel.onMethodCall(MethodCall("listen", mapOf("locale" to locale)), it)
    }

    @Test fun spanishWithoutSystemRecognitionAsksForPermission() {
        val replies = listen()
        assertTrue("A Spanish request must wait for permission", replies.values.isEmpty())
        val request = shadowOf(activity).lastRequestedPermission
        assertArrayEquals(arrayOf(RECORD_AUDIO), request.requestedPermissions)
        assertNull(audio.lastAudioFocusRequest)
        channel.permissionResult(request.requestCode, false)
        assertEquals(listOf(null), replies.values)
        assertTrue(pending.isEmpty())
    }

    @Test fun permissionSheetCanPauseAndResumeWithoutDoubleCapture() {
        val replies = listen("es_MX")
        val request = shadowOf(activity).lastRequestedPermission
        channel.pause()
        grant()
        channel.permissionResult(request.requestCode, true)
        assertTrue(pending.isEmpty())
        channel.resume()
        channel.resume()
        assertEquals(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE, audio.lastAudioFocusRequest.durationHint)
        pending.single()("hola")
        main.idle()
        assertEquals(listOf("hola"), replies.values)
        assertNotNull(audio.lastAbandonedAudioFocusRequest)
    }

    @Test fun staleGrantCannotStartAReplacement() {
        val old = listen()
        val first = shadowOf(activity).lastRequestedPermission.requestCode
        val next = listen()
        val second = shadowOf(activity).lastRequestedPermission.requestCode
        grant()
        channel.permissionResult(first, true)
        assertTrue(pending.isEmpty())
        assertEquals(listOf(null), old.values)
        channel.stop()
        channel.permissionResult(second, true)
        assertTrue(pending.isEmpty())
        assertEquals(listOf(null), next.values)
    }

    @Test fun grantIsRecheckedAndFocusDenialCannotOpenMic() {
        val noPermission = listen()
        channel.permissionResult(shadowOf(activity).lastRequestedPermission.requestCode, true)
        assertEquals(listOf(null), noPermission.values)
        grant()
        audio.setNextFocusRequestResponse(AudioManager.AUDIOFOCUS_REQUEST_FAILED)
        assertEquals(listOf(null), listen().values)
        assertTrue(pending.isEmpty())
    }

    @Test fun unsupportedLanguageNeverRequestsPermissionOrStartsSpanish() {
        assertEquals(listOf(null), listen("fr-FR").values)
        assertNull(shadowOf(activity).lastRequestedPermission)
        assertTrue(pending.isEmpty())
    }

    @Test fun lossOfFocusCancelsAndIgnoresLateDelivery() {
        grant()
        val replies = listen()
        audio.lastAudioFocusRequest.listener.onAudioFocusChange(AudioManager.AUDIOFOCUS_LOSS_TRANSIENT)
        main.idle()
        assertEquals(1, cancellations)
        pending.single()("late")
        main.idle()
        assertEquals(listOf(null), replies.values)
        assertNotNull(audio.lastAbandonedAudioFocusRequest)
    }

    @Test fun pauseStopDisposeAndReplacementSuppressOldReplies() {
        grant()
        val first = listen()
        val second = listen()
        pending.first()("late")
        main.idle()
        assertTrue(second.values.isEmpty())
        channel.pause()
        channel.resume()
        val third = listen()
        channel.stop()
        val last = listen()
        channel.dispose()
        pending.forEach { it("late") }
        main.idle()
        assertEquals(4, cancellations)
        for (replies in listOf(first, second, third, last)) assertEquals(listOf(null), replies.values)
    }

    @Test fun deadlinesResolveOnceAndDoNotRestartTheMic() {
        val waiting = listen()
        val permission = shadowOf(activity).lastRequestedPermission.requestCode
        main.idleFor(Duration.ofSeconds(60))
        grant()
        channel.permissionResult(permission, true)
        assertTrue(pending.isEmpty())
        assertEquals(listOf(null), waiting.values)
        val listening = listen()
        main.idleFor(Duration.ofSeconds(20))
        pending.single()("late")
        main.idle()
        assertEquals(1, cancellations)
        assertEquals(listOf(null), listening.values)
    }

    @Test @Config(sdk = [35])
    fun missingServiceOnModernAndroidUsesSpanish() {
        ShadowSpeechRecognizer.setIsOnDeviceRecognitionAvailable(false)
        grant()
        val replies = listen()
        pending.single()(null)
        main.idle()
        assertEquals(listOf(null), replies.values)
    }

    @Test @Config(sdk = [35])
    fun availableProviderTakesPriority() {
        ShadowSpeechRecognizer.setIsOnDeviceRecognitionAvailable(true)
        grant()
        val replies = listen()
        main.idle()
        val provider = shadowOf(ShadowSpeechRecognizer.getLatestSpeechRecognizer())
        provider.triggerOnResults(Bundle().apply {
            putStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION, arrayListOf(" hola "))
        })
        main.idle()
        assertEquals(listOf("hola"), replies.values)
        assertTrue(pending.isEmpty())
    }

    @Test @Config(sdk = [35])
    fun missingLanguagePackFallsBackOnceBeforeRecording() {
        ShadowSpeechRecognizer.setIsOnDeviceRecognitionAvailable(true)
        grant()
        val replies = listen()
        main.idle()
        val provider = shadowOf(ShadowSpeechRecognizer.getLatestSpeechRecognizer())
        provider.triggerOnError(SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE)
        main.idle()
        pending.single()("hola")
        main.idle()
        assertEquals(listOf("hola"), replies.values)
    }

    @Test @Config(sdk = [35])
    fun staleSystemConfigurationCanFallBackBeforeTheMicStarts() {
        ShadowSpeechRecognizer.setIsOnDeviceRecognitionAvailable(true)
        grant()
        val replies = listen()
        main.idle()
        val service = shadowOf(ShadowSpeechRecognizer.getLatestSpeechRecognizer())
        service.triggerOnError(SpeechRecognizer.ERROR_CLIENT)
        main.idle()
        pending.single()("hola")
        main.idle()
        assertEquals(listOf("hola"), replies.values)
    }

    @Test @Config(sdk = [35])
    fun noSecondRecordingAfterDenialSilenceOrAnActiveProvider() {
        ShadowSpeechRecognizer.setIsOnDeviceRecognitionAvailable(true)
        grant()
        for (error in listOf(
            SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS,
            SpeechRecognizer.ERROR_NO_MATCH,
            SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
            SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
        )) {
            val replies = listen()
            main.idle()
            val provider = shadowOf(ShadowSpeechRecognizer.getLatestSpeechRecognizer())
            if (error == SpeechRecognizer.ERROR_SERVER_DISCONNECTED) provider.triggerOnReadyForSpeech(Bundle())
            provider.triggerOnError(error)
            main.idle()
            assertEquals(listOf(null), replies.values)
        }
        assertTrue(pending.isEmpty())
    }

    private class Replies : MethodChannel.Result {
        val values = mutableListOf<Any?>()
        override fun success(result: Any?) { values.add(result) }
        override fun error(code: String, message: String?, details: Any?) = error("channel error")
        override fun notImplemented() = error("unexpected method")
    }

    private object Messenger : BinaryMessenger {
        override fun send(channel: String, message: ByteBuffer?) = Unit
        override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) = Unit
        override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) = Unit
    }
}
