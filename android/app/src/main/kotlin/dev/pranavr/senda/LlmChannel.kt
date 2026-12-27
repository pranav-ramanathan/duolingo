package dev.pranavr.senda

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*

internal interface OnDeviceLlmBridge : AutoCloseable {
    suspend fun isAvailable(): Boolean
    suspend fun generate(prompt: String): String?
}

internal class LlmChannel(
    messenger: BinaryMessenger,
    private val bridge: OnDeviceLlmBridge? = createLlmBridge(),
) {
    private val channel = MethodChannel(messenger, "dev.pranavr.senda/on_device_llm")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "isAvailable" && call.method != "generate") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            scope.launch {
                val value = llmResponse(call, bridge)
                main.post { if (scope.isActive) result.success(value) }
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        scope.cancel()
        scope.coroutineContext.job.invokeOnCompletion { bridge?.close() }
    }
}

internal suspend fun llmResponse(call: MethodCall, bridge: OnDeviceLlmBridge?): Any? = try {
    when (call.method) {
        "isAvailable" -> withTimeoutOrNull(2_000) { bridge?.isAvailable() } == true
        "generate" -> withTimeoutOrNull(12_000) {
            call.argument<String>("prompt")?.takeIf { it.isNotBlank() }?.let { bridge?.generate(it) }
        }
        else -> null
    }
} catch (cancelled: CancellationException) {
    throw cancelled
} catch (_: Exception) {
    null
} catch (_: LinkageError) {
    null
}
