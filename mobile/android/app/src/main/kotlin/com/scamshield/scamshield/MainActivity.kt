package com.scamshield.scamshield

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Passes content from other apps to Flutter over the "scamshield/share" channel:
 *  - text shared with the Share menu, or selected and sent with the text selection menu
 *  - images (screenshots) shared with the Share menu, copied to the app's cache first
 * Each item is sent as {"kind": "text" | "image", "value": text or file path}.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingShare: Map<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingShare = readShare(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "scamshield/share").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialShare") {
                    result.success(pendingShare)
                    pendingShare = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    // The app was already open (launchMode singleTop) and received something new.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readShare(intent)?.let { channel?.invokeMethod("shared", it) }
    }

    private fun readShare(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        return when (intent.action) {
            Intent.ACTION_PROCESS_TEXT ->
                intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()?.let { text(it) }
            Intent.ACTION_SEND -> when {
                intent.type == "text/plain" -> intent.getStringExtra(Intent.EXTRA_TEXT)?.let { text(it) }
                intent.type?.startsWith("image/") == true ->
                    streamUri(intent)?.let { copyToCache(it) }?.let { mapOf("kind" to "image", "value" to it) }
                else -> null
            }
            else -> null
        }
    }

    private fun text(value: String) = mapOf("kind" to "text", "value" to value)

    private fun streamUri(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    /** Shared images arrive as content:// URIs; ML Kit needs a file path. */
    private fun copyToCache(uri: Uri): String? = try {
        val file = File(cacheDir, "shared_${System.currentTimeMillis()}.img")
        contentResolver.openInputStream(uri)?.use { input -> file.outputStream().use { input.copyTo(it) } }
        if (file.length() > 0) file.absolutePath else null
    } catch (e: Exception) {
        null
    }
}
