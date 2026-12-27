package dev.pranavr.senda

import android.Manifest
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var llm: LlmChannel? = null
    private var speech: SpeechChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        llm = LlmChannel(flutterEngine.dartExecutor.binaryMessenger)
        speech = SpeechChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        speech?.resume()
    }

    override fun onPause() {
        speech?.pause()
        super.onPause()
    }

    override fun onStop() {
        speech?.stop()
        super.onStop()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val mic = permissions.indexOf(Manifest.permission.RECORD_AUDIO)
        speech?.permissionResult(
            requestCode,
            grantResults.getOrNull(mic) == PackageManager.PERMISSION_GRANTED,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        llm?.dispose()
        llm = null
        speech?.dispose()
        speech = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
