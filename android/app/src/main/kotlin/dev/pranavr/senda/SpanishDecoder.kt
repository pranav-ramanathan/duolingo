package dev.pranavr.senda

import java.io.File
import kotlinx.coroutines.channels.ReceiveChannel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import org.json.JSONObject
import org.vosk.LibVosk
import org.vosk.LogLevel
import org.vosk.Model
import org.vosk.Recognizer

internal const val SAMPLE_RATE = 16_000

/** A single utterance of mono, signed PCM16. No expected text or grammar hints. */
internal suspend fun decodeSpanish(directory: File, audio: ReceiveChannel<ShortArray>): String? {
    LibVosk.setLogLevel(LogLevel.WARNINGS)
    Model(directory.absolutePath).use { model ->
        currentCoroutineContext().ensureActive()
        Recognizer(model, SAMPLE_RATE.toFloat()).use { decoder ->
            for (chunk in audio) {
                currentCoroutineContext().ensureActive()
                if (decoder.acceptWaveForm(chunk, chunk.size)) {
                    transcript(decoder.result)?.let { return it }
                }
            }
            currentCoroutineContext().ensureActive()
            return transcript(decoder.finalResult)
        }
    }
}

private fun transcript(json: String) =
    JSONObject(json).optString("text").trim().takeIf { it.isNotEmpty() }
