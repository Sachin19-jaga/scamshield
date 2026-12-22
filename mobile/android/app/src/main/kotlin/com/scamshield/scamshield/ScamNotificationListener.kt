package com.scamshield.scamshield

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.provider.Telephony
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Automatic protection: reads new message notifications (WhatsApp, SMS, Telegram),
 * checks the text with the same Dart detector as the app (run in a background
 * Flutter engine, entry point `notificationMain` in lib/main.dart), and posts
 * a warning notification for scam or suspicious messages.
 *
 * Nothing leaves the phone. The user must enable this in Android's
 * "Notification access" settings; the app links there.
 */
class ScamNotificationListener : NotificationListenerService() {
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var dartReady = false
    private val queue = ArrayDeque<Pair<String, String>>() // (sender, text) waiting for Dart
    // Text hash -> when it was last checked. Messaging apps repost the same
    // notification several times within seconds; a later resend is checked again.
    private val recent = LinkedHashMap<Int, Long>()

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName || sbn.packageName !in watchedPackages()) return
        val n = sbn.notification ?: return
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val extras = n.extras ?: return
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString()?.trim().orEmpty()
        if (text.length < 8 || SUMMARY.matches(text)) return
        val now = System.currentTimeMillis()
        val hash = text.hashCode()
        val last = recent[hash]
        if (last != null && now - last < REPOST_WINDOW_MS) return
        recent.remove(hash)
        recent[hash] = now
        if (recent.size > 100) recent.remove(recent.keys.first())
        Log.d(TAG, "checking a ${sbn.packageName} message (${text.length} chars)")

        val sender = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        queue.addLast(sender to text)
        ensureEngine()
        flush()
    }

    private fun watchedPackages(): Set<String> {
        val sms = Telephony.Sms.getDefaultSmsPackage(this)
        return if (sms != null) WATCHED + sms else WATCHED
    }

    private fun ensureEngine() {
        if (engine != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        // No plugins: the background entry point only needs assets and this channel.
        val e = FlutterEngine(applicationContext, null, false)
        channel = MethodChannel(e.dartExecutor.binaryMessenger, "scamshield/background").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "ready") {
                    dartReady = true
                    flush()
                }
                result.success(null)
            }
        }
        e.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "notificationMain")
        )
        engine = e
    }

    private fun flush() {
        val ch = channel ?: return
        if (!dartReady) return
        while (queue.isNotEmpty()) {
            val (sender, text) = queue.removeFirst()
            ch.invokeMethod("analyze", text, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    val r = result as? Map<*, *> ?: return
                    val verdict = r["verdict"] as? String ?: return
                    Log.d(TAG, "verdict=$verdict risk=${r["risk"]}")
                    if (verdict == "scam" || verdict == "suspicious") {
                        warn(
                            sender, text, verdict,
                            label(r["type_ta"], r["reason_ta"]), label(r["type_en"], r["reason_en"]),
                        )
                    }
                }
                override fun error(code: String, message: String?, details: Any?) {
                    Log.w(TAG, "detector error: $code $message")
                }
                override fun notImplemented() {}
            })
        }
    }

    /** "Digital arrest: Pressures you to stay on the call." (scam type is optional). */
    private fun label(type: Any?, reason: Any?): String? {
        val t = type as? String
        val r = reason as? String
        return when {
            t != null && r != null -> "$t: $r"
            else -> t ?: r
        }
    }

    private fun warn(sender: String, text: String, verdict: String, reasonTa: String?, reasonEn: String?) {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(ALERT_CHANNEL, "Scam alerts", NotificationManager.IMPORTANCE_HIGH)
            )
        }
        val scam = verdict == "scam"
        val title = (if (scam) "⚠ மோசடி எச்சரிக்கை / Scam alert" else "⚠ சந்தேகம் / Suspicious message") +
            if (sender.isNotEmpty()) ": $sender" else ""
        val body = listOfNotNull(reasonTa, reasonEn).joinToString("\n")
            .ifEmpty { "Tap to see why. / ஏன் என்று பார்க்க தட்டவும்." }

        // Tapping opens the app with the message, like sharing it there.
        val open = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_SEND
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val pending = PendingIntent.getActivity(
            this, text.hashCode(), open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, ALERT_CHANNEL)
        else @Suppress("DEPRECATION") Notification.Builder(this)
        val notification = builder
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        try {
            nm.notify(text.hashCode(), notification)
        } catch (e: SecurityException) {
            // Notification permission not granted (Android 13+): nothing to show.
        }
    }

    override fun onDestroy() {
        engine?.destroy()
        engine = null
        super.onDestroy()
    }

    companion object {
        const val ALERT_CHANNEL = "scam_alerts"
        private const val TAG = "ScamShield"
        private const val REPOST_WINDOW_MS = 60_000L
        private val WATCHED = setOf(
            "com.whatsapp", "com.whatsapp.w4b", "org.telegram.messenger",
            "com.google.android.apps.messaging", "com.samsung.android.messaging",
        )
        // WhatsApp-style summaries such as "3 new messages" carry no message text.
        private val SUMMARY = Regex("""^\d+ new messages?( from \d+ chats?)?$""", RegexOption.IGNORE_CASE)
    }
}
