package com.muhammedzain.riyad

import android.os.Environment
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// AudioServiceActivity (just_audio_background) keeps playback and the media
// notification connected to the Flutter engine when the app goes to background.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dars/storage").setMethodCallHandler { call, result ->
            if (call.method == "places") result.success(places()) else result.notImplemented()
        }
    }

    // This app's own folder in Android/media, on the phone and on a memory card.
    private fun places(): List<Map<String, Any>> = externalMediaDirs.filterNotNull().map {
        mapOf("path" to it.path, "card" to isCard(it), "free" to it.usableSpace)
    }

    private fun isCard(dir: File) = try {
        Environment.isExternalStorageRemovable(dir)
    } catch (_: IllegalArgumentException) {
        false
    }
}
