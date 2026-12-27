package dev.pranavr.senda

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.ReceiveChannel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

internal fun interface SpanishInput {
    fun listen(context: Context, result: (String?) -> Unit): () -> Unit
}

internal object OfflineSpanish : SpanishInput {
    override fun listen(context: Context, result: (String?) -> Unit): () -> Unit {
        val job = CoroutineScope(Dispatchers.IO).launch {
            val text = try {
                listenOnce({ capture(context, it) }) { audio ->
                    val dir = SpanishModel.install(context.noBackupFilesDir) {
                        context.assets.open("${SpanishModel.NAME}.zip")
                    }
                    currentCoroutineContext().ensureActive()
                    decodeSpanish(dir, audio)
                }
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                null
            } catch (_: LinkageError) {
                // Missing or incompatible native library.
                null
            }
            ensureActive()
            result(text)
        }
        return { job.cancel() }
    }

    private suspend fun capture(context: Context, audio: SendChannel<ShortArray>) {
        val permission = context.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
        check(permission == PackageManager.PERMISSION_GRANTED)
        val mono = AudioFormat.CHANNEL_IN_MONO
        val pcm = AudioFormat.ENCODING_PCM_16BIT
        val minimum = AudioRecord.getMinBufferSize(SAMPLE_RATE, mono, pcm)
        check(minimum > 0)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, SAMPLE_RATE, mono, pcm,
            maxOf(minimum, SAMPLE_RATE),
        )
        try {
            check(recorder.state == AudioRecord.STATE_INITIALIZED)
            currentCoroutineContext().ensureActive()
            recorder.startRecording()
            check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            repeat(MAX_CHUNKS) {
                val chunk = ShortArray(SAMPLE_RATE / 10)
                var offset = 0
                while (offset < chunk.size) {
                    currentCoroutineContext().ensureActive()
                    val count = recorder.read(
                        chunk, offset, chunk.size - offset, AudioRecord.READ_NON_BLOCKING,
                    )
                    check(count >= 0)
                    if (count == 0) delay(10) else offset += count
                }
                audio.send(chunk)
            }
        } finally {
            runCatching {
                if (recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING) recorder.stop()
            }
            recorder.release()
        }
    }
}

private const val MAX_CHUNKS = 120 // 12 seconds at 100 ms per chunk, at most 384 KB in memory.

// A replacement waits for the old recorder to release, even across activity recreation.
private val sessions = Mutex()

// Capture the first words while the model loads. Cancellation also stops a stalled read.
internal suspend fun listenOnce(
    record: suspend (SendChannel<ShortArray>) -> Unit,
    recognize: suspend (ReceiveChannel<ShortArray>) -> String?,
): String? = sessions.withLock {
    coroutineScope {
        val audio = Channel<ShortArray>(MAX_CHUNKS)
        val microphone = launch {
            record(audio)
            audio.close()
        }
        try {
            recognize(audio)
        } finally {
            microphone.cancel()
            audio.cancel()
        }
    }
}
