package dev.pranavr.senda

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield
import org.junit.Assert.*
import org.junit.Test

class OfflineSpanishTest {
    @Test(timeout = 5_000) fun firstWordsSurviveSlowPreparation() = runBlocking {
        val sent = CompletableDeferred<Unit>()
        val text = listenOnce({ audio ->
            audio.send(shortArrayOf(1, 2))
            audio.send(shortArrayOf(3, 4))
            sent.complete(Unit)
        }) { audio ->
            sent.await()
            assertArrayEquals(shortArrayOf(1, 2), audio.receive())
            assertArrayEquals(shortArrayOf(3, 4), audio.receive())
            assertTrue(audio.receiveCatching().isClosed)
            "heard"
        }
        assertEquals("heard", text)
    }

    @Test(timeout = 5_000) fun endpointReleasesRecorderBeforeReply() = runBlocking {
        var released = false
        val text = listenOnce({ audio ->
            try {
                audio.send(shortArrayOf(1))
                awaitCancellation()
            } finally {
                released = true
            }
        }) { audio ->
            audio.receive()
            "heard"
        }
        assertTrue(released)
        assertEquals("heard", text)
    }

    @Test(timeout = 5_000) fun cancellationDuringLoadClosesMicAndSuppressesReply() = runBlocking {
        val started = CompletableDeferred<Unit>()
        var released = false
        var replied = false
        val job = launch {
            listenOnce({
                try {
                    started.complete(Unit)
                    awaitCancellation()
                } finally {
                    released = true
                }
            }) { awaitCancellation() }
            replied = true
        }
        started.await()
        job.cancelAndJoin()
        assertTrue(released)
        assertFalse(replied)
    }

    @Test(timeout = 5_000) fun replacementWaitsUntilTheOldMicIsReleased() = runBlocking {
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        var inUse = false
        val first = launch {
            listenOnce({
                inUse = true
                started.complete(Unit)
                try {
                    awaitCancellation()
                } finally {
                    withContext(NonCancellable) { release.await() }
                    inUse = false
                }
            }) { awaitCancellation() }
        }
        started.await()
        first.cancel()
        val next = async {
            listenOnce({ audio ->
                check(!inUse)
                audio.send(shortArrayOf(1))
            }) { audio ->
                audio.receive()
                "second"
            }
        }
        yield()
        assertTrue(inUse)
        release.complete(Unit)
        first.join()
        assertEquals("second", next.await())
    }

    @Test(timeout = 5_000) fun recorderFailureInterruptsDecoderWaitingForInput() {
        assertThrows(SecurityException::class.java) {
            runBlocking {
                listenOnce({ throw SecurityException() }) {
                    it.receive()
                    null
                }
            }
        }
    }
}
