package dev.pranavr.senda

import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation

internal fun createLlmBridge(): OnDeviceLlmBridge = NanoBridge()

private class NanoBridge : OnDeviceLlmBridge {
    private val client = lazy { Generation.getClient() }

    // Never request a download or treat package presence as model readiness.
    override suspend fun isAvailable() = client.value.checkStatus() == FeatureStatus.AVAILABLE

    override suspend fun generate(prompt: String) =
        client.value.generateContent(prompt).candidates.firstOrNull()?.text

    override fun close() {
        if (client.isInitialized()) client.value.close()
    }
}
