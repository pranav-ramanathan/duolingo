package dev.pranavr.senda

import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.file.Files
import java.security.MessageDigest
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout

/** Host-only verification. No Android context, microphone, platform channel or grading path. */
fun main(args: Array<String>) = runBlocking {
    val parent = Files.createTempDirectory("senda-vosk").toFile()
    try {
        val model = SpanishModel.install(parent) {
            File(args[0], "${SpanishModel.NAME}.zip").inputStream()
        }
        val examples = listOf(
            "Un café, por favor.", "¡Buenos días!", "Con leche.", "Sin azúcar.", "Gracias.",
            "Una tostada, por favor.", "Pan con tomate.", "¿Hay fruta?", "Un trozo de tarta.",
            "Eso es todo.", "Para tomar aquí.", "Para llevar, por favor.",
        )
        for ((index, text) in examples.withIndex()) {
            val hash = MessageDigest.getInstance("SHA-256").digest(text.toByteArray())
                .joinToString("") { "%02x".format(it) }
            val pcm = readClip(File(args[1], "$hash.ogg"))
            val result = decodeSpanish(model, chunks(pcm))
            val expected = text.lowercase().replace(Regex("[^\\p{L} ]"), "")
            check(result == expected) { "Unexpected result for Spanish fixture ${index + 1}" }
            if (index == 0) {
                // Keep the input open. A live pause must end the utterance without an EOF.
                val live = chunks(pcm + ShortArray(SAMPLE_RATE * 2), close = false)
                try {
                    check(withTimeout(10_000) { decodeSpanish(model, live) } == expected)
                } finally {
                    live.cancel()
                }
            }
        }
        check(decodeSpanish(model, chunks(ShortArray(SAMPLE_RATE * 2))) == null)
        println("Matched ${examples.size} Spanish recordings, detected a pause and rejected silence.")
    } finally {
        parent.deleteRecursively()
    }
}

private fun readClip(file: File): ShortArray {
    check(file.isFile)
    val process = ProcessBuilder(
        "ffmpeg", "-nostdin", "-loglevel", "error", "-i", file.absolutePath,
        "-t", "12", "-ac", "1", "-ar", SAMPLE_RATE.toString(), "-f", "s16le", "pipe:1",
    ).redirectError(ProcessBuilder.Redirect.INHERIT).start()
    val bytes = process.inputStream.use { it.readBytes() }
    check(process.waitFor() == 0 && bytes.isNotEmpty() && bytes.size % 2 == 0)
    return ShortArray(bytes.size / 2).also {
        ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(it)
    }
}

private fun chunks(pcm: ShortArray, close: Boolean = true): Channel<ShortArray> {
    val audio = Channel<ShortArray>(Channel.UNLIMITED)
    val size = SAMPLE_RATE / 10
    for (offset in pcm.indices step size) {
        audio.trySend(pcm.copyOfRange(offset, minOf(offset + size, pcm.size))).getOrThrow()
    }
    if (close) audio.close()
    return audio
}
