package dev.pranavr.senda

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.Locale

/** One foreground operation owns the microphone or speaker and its Flutter reply. */
internal class SpeechChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val spanish: SpanishInput = OfflineSpanish,
) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "dev.pranavr.senda/speech")
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private var resumed = false
    private var current: Request? = null
    private var engine: TextToSpeech? = null
    private var utterance = 0L
    private var permissionSequence = 0

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "stop") {
            stop()
            return result.success(null)
        }
        val args = call.arguments as? Map<*, *>
        val tag = (args?.get("locale") as? String).orEmpty().replace('_', '-')
        val locale = Locale.forLanguageTag(tag)
        val request = when (call.method) {
            "speak" -> {
                val text = args?.get("text") as? String
                val rate = (args?.get("rate") as? Number)?.toFloat()
                if (text.isNullOrBlank() || rate == null || !rate.isFinite() || rate <= 0f) {
                    return result.success(false)
                }
                Playback(result, locale, text, rate)
            }
            "listen" -> Listening(result, locale)
            else -> return result.notImplemented()
        }
        stop()
        current = request
        if (!resumed || locale.language != "es") return request.finish()
        request.runIfCurrent { request.start() }
    }

    fun resume() {
        resumed = true
        (current as? Listening)?.startIfReady()
    }

    fun pause() {
        resumed = false
        // The runtime permission sheet can itself pause the activity.
        if ((current as? Listening)?.permissionCode == null) stop()
        closeEngine()
    }

    fun permissionResult(code: Int, granted: Boolean) {
        val request = current as? Listening ?: return
        if (request.permissionCode != code) return
        request.permissionCode = null
        if (granted) request.startIfReady() else request.finish()
    }

    fun stop() {
        current?.finish()
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        stop()
        closeEngine()
    }

    private fun closeEngine() {
        val tts = engine ?: return
        engine = null
        runCatching { tts.stop() }
        runCatching { tts.shutdown() }
    }

    private abstract inner class Request(
        private val result: MethodChannel.Result,
        private val failure: Any?,
    ) {
        private val timeout = Runnable { runIfCurrent { onTimeout() } }
        private var releaseFocus: (() -> Unit)? = null
        private var focusGeneration = 0

        abstract fun start()
        abstract fun release(successful: Boolean)
        open fun onTimeout() = finish()

        fun runIfCurrent(action: () -> Unit) {
            if (current !== this) return
            try {
                action()
            } catch (_: RuntimeException) {
                // A provider can disappear or lose permission between checks and use.
                finish()
            }
        }

        fun deadline(milliseconds: Long) {
            main.removeCallbacks(timeout)
            main.postDelayed(timeout, milliseconds)
        }

        fun finish(value: Any? = failure) {
            if (current !== this) return
            current = null
            main.removeCallbacks(timeout)
            release(value != failure)
            abandonFocus()
            result.success(value)
        }

        fun abandonFocus() {
            focusGeneration++
            runCatching { releaseFocus?.invoke() }
            releaseFocus = null
        }

        @Suppress("DEPRECATION")
        fun acquireFocus(gain: Int): Boolean {
            val audio = activity.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                ?: return false
            val generation = focusGeneration
            val listener = AudioManager.OnAudioFocusChangeListener { change ->
                if (change < 0) main.post { if (focusGeneration == generation) finish() }
            }
            val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val focus = AudioFocusRequest.Builder(gain)
                    .setAudioAttributes(attributes)
                    .setWillPauseWhenDucked(true)
                    .setOnAudioFocusChangeListener(listener, main)
                    .build()
                releaseFocus = { audio.abandonAudioFocusRequest(focus) }
                audio.requestAudioFocus(focus)
            } else {
                releaseFocus = { audio.abandonAudioFocus(listener) }
                audio.requestAudioFocus(listener, AudioManager.STREAM_MUSIC, gain)
            }
            return status == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private inner class Playback(
        result: MethodChannel.Result,
        private val locale: Locale,
        private val text: String,
        private val rate: Float,
    ) : Request(result, false) {
        val id = (++utterance).toString()
        private var player: MediaPlayer? = null

        override fun start() {
            try {
                // The recording pack is keyed by the original bytes, including whitespace.
                val digest = MessageDigest.getInstance("SHA-256")
                    .digest(text.toByteArray(Charsets.UTF_8))
                    .joinToString("") { (it.toInt() and 255).toString(16).padStart(2, '0') }
                activity.assets.openFd("voice/es/$digest.ogg").use { asset ->
                    val clip = MediaPlayer()
                    player = clip
                    clip.setAudioAttributes(attributes)
                    clip.setDataSource(asset.fileDescriptor, asset.startOffset, asset.length)
                    clip.setOnPreparedListener(::playClip)
                    clip.setOnCompletionListener { if (player === it) finish(true) }
                    clip.setOnErrorListener { failed, _, _ ->
                        fallback(failed)
                        true
                    }
                    deadline(4_000)
                    clip.prepareAsync()
                }
            } catch (_: Exception) {
                // Missing/compressed assets and decoder setup failures both use local TTS.
                releaseClip()
                startTts()
            }
        }

        private fun playClip(clip: MediaPlayer) = runIfCurrent {
            if (player !== clip) return@runIfCurrent
            if (!acquireFocus(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)) return@runIfCurrent finish()
            try {
                val duration = clip.duration.coerceAtLeast(1_000) / rate
                deadline(5_000 + duration.toLong().coerceAtMost(600_000))
                if (rate == 1f) {
                    clip.start()
                } else {
                    // A nonzero speed starts a prepared MediaPlayer.
                    clip.playbackParams = PlaybackParams().allowDefaults()
                        .setAudioFallbackMode(PlaybackParams.AUDIO_FALLBACK_MODE_FAIL)
                        .setPitch(1f)
                        .setSpeed(rate)
                }
            } catch (_: RuntimeException) {
                fallback(clip)
            }
        }

        private fun releaseClip() {
            val clip = player ?: return
            player = null
            runCatching { clip.release() }
        }

        private fun fallback(clip: MediaPlayer) = runIfCurrent {
            if (player !== clip) return@runIfCurrent
            releaseClip()
            abandonFocus()
            startTts()
        }

        override fun onTimeout() {
            val clip = player
            if (clip == null) finish() else fallback(clip)
        }

        private fun startTts() {
            if (text.length > TextToSpeech.getMaxSpeechInputLength()) return finish()
            engine?.let { return playTts(it) }
            deadline(10_000)
            engine = TextToSpeech(activity.applicationContext) { status ->
                // Initialization can report failure synchronously, before assignment.
                main.post {
                    runIfCurrent {
                        val tts = engine
                        if (status != TextToSpeech.SUCCESS || tts == null ||
                            tts.setOnUtteranceProgressListener(progress) != TextToSpeech.SUCCESS ||
                            tts.setAudioAttributes(attributes) != TextToSpeech.SUCCESS
                        ) finish() else playTts(tts)
                    }
                }
            }
        }

        private fun matches(voice: Voice): Boolean =
            !voice.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in voice.features.orEmpty() &&
                voice.locale.language == locale.language &&
                (locale.country.isEmpty() || voice.locale.country == locale.country) &&
                (locale.script.isEmpty() || voice.locale.script == locale.script)

        private fun playTts(tts: TextToSpeech) {
            // setLanguage can select a network voice or trigger a download.
            val voice = tts.voices?.filter(::matches)
                ?.maxWithOrNull(compareBy<Voice>({ it.quality }, { -it.latency }, { it.name }))
                ?: return finish()
            if (tts.setVoice(voice) != TextToSpeech.SUCCESS ||
                tts.voice?.takeIf(::matches)?.name != voice.name ||
                tts.setSpeechRate(rate) != TextToSpeech.SUCCESS ||
                !acquireFocus(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            ) return finish()
            deadline(10_000 + (text.length * 200.0 / rate).coerceAtMost(600_000.0).toLong())
            if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
                finish()
            }
        }

        override fun release(successful: Boolean) {
            releaseClip()
            if (!successful) closeEngine()
        }
    }

    private val progress = object : UtteranceProgressListener() {
        override fun onStart(id: String?) = Unit
        override fun onDone(id: String?) = complete(id, true)
        override fun onError(id: String?) = complete(id, false)
        override fun onStop(id: String?, interrupted: Boolean) = complete(id, false)

        private fun complete(id: String?, played: Boolean) {
            main.post {
                val playback = current as? Playback
                if (playback != null && playback.id == id) playback.finish(played)
            }
        }
    }

    private inner class Listening(
        result: MethodChannel.Result,
        private val locale: Locale,
    ) : Request(result, null), RecognitionListener {
        var permissionCode: Int? = null
        private var recognizer: SpeechRecognizer? = null
        private var cancelSpanish: (() -> Unit)? = null
        private var providerStarted = false

        private fun hasPermission() =
            activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

        private fun hasSystemRecognizer() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            try {
                SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)
            } catch (_: RuntimeException) {
                false
            }

        override fun start() {
            if (locale.language != "es" && !hasSystemRecognizer()) return finish()
            if (hasPermission()) return startIfReady()

            // Ignore a late permission result after cancellation or replacement.
            val code = 0x5300 + (permissionSequence++ and 0xff)
            permissionCode = code
            deadline(60_000)
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), code)
        }

        fun startIfReady() = runIfCurrent {
            if (!resumed || permissionCode != null || recognizer != null || cancelSpanish != null) {
                return@runIfCurrent
            }
            if (!hasPermission() || !acquireFocus(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)) {
                return@runIfCurrent finish()
            }

            deadline(20_000)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || !hasSystemRecognizer()) {
                return@runIfCurrent startSpanish()
            }
            try {
                val local = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
                recognizer = local
                local.setRecognitionListener(this)
                local.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale.toLanguageTag())
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                })
            } catch (_: SecurityException) {
                finish()
            } catch (_: RuntimeException) {
                startSpanish()
            }
        }

        private fun startSpanish() {
            if (current !== this || cancelSpanish != null) return
            if (locale.language != "es" || providerStarted || !resumed || !hasPermission()) return finish()
            releaseSystem(false)
            cancelSpanish = spanish.listen(activity.applicationContext) { text ->
                main.post { finish(text) }
            }
        }

        override fun onResults(results: Bundle?) = runIfCurrent {
            if (recognizer == null) return@runIfCurrent
            val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()?.trim()
            finish(text?.takeIf { it.isNotEmpty() })
        }

        private fun releaseSystem(successful: Boolean) {
            val local = recognizer ?: return
            recognizer = null
            if (!successful) runCatching { local.cancel() }
            runCatching { local.destroy() }
        }

        override fun release(successful: Boolean) {
            releaseSystem(successful)
            cancelSpanish?.invoke()
            cancelSpanish = null
        }

        override fun onError(error: Int) = runIfCurrent {
            if (recognizer == null) return@runIfCurrent
            when (error) {
                // A configured but uninstalled Android recognition service can fail to bind.
                SpeechRecognizer.ERROR_CLIENT,
                SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE,
                SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
                SpeechRecognizer.ERROR_SERVER -> startSpanish()
                else -> finish()
            }
        }

        override fun onReadyForSpeech(params: Bundle?) { providerStarted = true }
        override fun onBeginningOfSpeech() { providerStarted = true }
        override fun onRmsChanged(rmsdB: Float) = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEndOfSpeech() { providerStarted = true }
        override fun onPartialResults(partialResults: Bundle?) = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }
}
