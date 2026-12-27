package dev.pranavr.senda

import io.flutter.plugin.common.MethodCall
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test

class LlmChannelTest {
    private val probe = MethodCall("isAvailable", null)
    private val request = MethodCall("generate", mapOf("prompt" to "Hola"))

    @Test fun missingClientDegradesCleanly() = runBlocking {
        assertEquals(false, llmResponse(probe, null))
        assertNull(llmResponse(request, null))
    }

    @Test fun forwardsPromptAndHandlesServiceFailure() = runBlocking {
        var ready = true
        val bridge = object : OnDeviceLlmBridge {
            override suspend fun isAvailable() = ready
            override suspend fun generate(prompt: String): String {
                check(ready)
                return "Reply to $prompt"
            }
            override fun close() = Unit
        }
        assertEquals(true, llmResponse(probe, bridge))
        assertEquals("Reply to Hola", llmResponse(request, bridge))
        assertNull(llmResponse(MethodCall("generate", null), bridge))
        ready = false
        assertNull(llmResponse(request, bridge))
    }
}
