package com.muhammedzain.riyad

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dars/app").setMethodCallHandler { call, result ->
            when (call.method) {
                "installed" -> result.success(installed())
                "openStore" -> result.success(openStore())
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun installed(): Map<String, Any> {
        val about = packageManager.getPackageInfo(packageName, 0)
        val source = if (Build.VERSION.SDK_INT >= 30) {
            packageManager.getInstallSourceInfo(packageName).installingPackageName
        } else {
            packageManager.getInstallerPackageName(packageName)
        }
        return mapOf("code" to about.versionCode, "fromPlay" to (source == PLAY))
    }

    // This app's page in Google Play, or in the browser where there is no Play.
    private fun openStore(): Boolean {
        val pages = listOf(
            Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageName")).setPackage(PLAY),
            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$packageName")),
        )
        return pages.any {
            try {
                startActivity(it)
                true
            } catch (_: ActivityNotFoundException) {
                false
            }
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

    private companion object {
        const val PLAY = "com.android.vending"
    }
}
