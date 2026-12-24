package com.aistudio.zad.wrtqvx

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.TimeZone

/**
 * The daily sentences Dart asked for (lib/shared/alerts/data/spoken_alerts.dart)
 * and one alarm for each, a few seconds after its time so the ring is heard
 * first. The ring is flutter_local_notifications' own and is never touched.
 * What to say, and whether to say it at all, is decided in Dart. Kept in
 * noBackupFilesDir so a sentence is never restored onto another phone.
 */
object ZadSpeechAlarms {
    const val ACTION_SPEAK = "com.aistudio.zad.wrtqvx.SPEAK"
    const val EXTRA_KEY = "key"
    const val EXTRA_DUE = "due"

    private const val FILE = "zad_speech.json"
    private const val AFTER_RING_MS = 5_000L

    /** Replaces everything [group] had; other groups stay. */
    fun replace(context: Context, group: String, alerts: List<Map<String, Any?>>) {
        val all = read(context)
        all.optJSONArray(group)?.let { old -> each(old) { cancel(context, key(group, it)) } }
        if (alerts.isEmpty()) {
            all.remove(group)
        } else {
            val kept = JSONArray()
            for (alert in alerts) kept.put(JSONObject(alert))
            all.put(group, kept)
        }
        write(context, all)
        each(all.optJSONArray(group) ?: return) { arm(context, group, it) }
    }

    fun clear(context: Context) {
        val all = read(context)
        for (group in all.keys()) {
            all.optJSONArray(group)?.let { old -> each(old) { cancel(context, key(group, it)) } }
        }
        File(context.noBackupFilesDir, FILE).delete()
        ZadSpeaker.stop()
    }

    /** After a reboot or an update, which drop every alarm. */
    fun rearm(context: Context) {
        val all = read(context)
        for (group in all.keys()) {
            all.optJSONArray(group)?.let { list -> each(list) { arm(context, group, it) } }
        }
    }

    /** The alert stored under [key] and its group, or null when cancelled. */
    fun find(context: Context, key: String): Pair<String, JSONObject>? {
        val group = key.substringBefore('/')
        val list = read(context).optJSONArray(group) ?: return null
        for (i in 0 until list.length()) {
            val alert = list.getJSONObject(i)
            if (key(group, alert) == key) return group to alert
        }
        return null
    }

    /** Arms the next occurrence of [alert]'s time of day in its own zone. */
    fun arm(context: Context, group: String, alert: JSONObject) {
        val now = System.currentTimeMillis()
        val at = Calendar.getInstance(TimeZone.getTimeZone(alert.getString("zone"))).apply {
            set(Calendar.HOUR_OF_DAY, alert.getInt("hour"))
            set(Calendar.MINUTE, alert.getInt("minute"))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis + AFTER_RING_MS <= now) add(Calendar.DAY_OF_MONTH, 1)
        }
        val due = at.timeInMillis
        val trigger = due + AFTER_RING_MS
        val operation = operation(context, key(group, alert), due)
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        if (exact) {
            // An alarm clock, not allow-while-idle: Doze lets an app's
            // allow-while-idle alarms fire once in nine minutes, so a second
            // one here could hold back the ring of the next dose.
            try {
                val show = PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_IMMUTABLE,
                )
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(trigger, show), operation)
                return
            } catch (e: SecurityException) {
                // Permission gone between the check and the call.
            }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, operation)
    }

    /** Whether one of the notifications the sentence speaks for still shows. */
    fun showing(context: Context, alert: JSONObject): Boolean {
        val ids = alert.getJSONArray("watch")
        val wanted = (0 until ids.length()).map { ids.getInt(it) }.toSet()
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return notifications.activeNotifications.any { it.id in wanted }
    }

    private fun cancel(context: Context, key: String) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(operation(context, key, 0L))
    }

    // The key is in the data uri, so two alerts never share a PendingIntent.
    private fun operation(context: Context, key: String, due: Long): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ZadSpeakReceiver::class.java)
                .setAction(ACTION_SPEAK)
                .setData(Uri.parse("zadspeak://$key"))
                .addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
                .putExtra(EXTRA_KEY, key)
                .putExtra(EXTRA_DUE, due),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun key(group: String, alert: JSONObject) = "$group/${alert.getInt("id")}"

    private fun each(list: JSONArray, action: (JSONObject) -> Unit) {
        for (i in 0 until list.length()) action(list.getJSONObject(i))
    }

    private fun read(context: Context): JSONObject = try {
        JSONObject(File(context.noBackupFilesDir, FILE).readText())
    } catch (e: Exception) {
        JSONObject()
    }

    private fun write(context: Context, all: JSONObject) {
        File(context.noBackupFilesDir, FILE).writeText(all.toString())
    }
}

/** A sentence's time, or a reboot. Never exported. */
class ZadSpeakReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ZadSpeechAlarms.ACTION_SPEAK) {
            ZadSpeechAlarms.rearm(context)
            return
        }
        val key = intent.getStringExtra(ZadSpeechAlarms.EXTRA_KEY) ?: return
        val (group, alert) = ZadSpeechAlarms.find(context, key) ?: return
        ZadSpeechAlarms.arm(context, group, alert)
        // Inexact or held back by the phone: a voice long after the ring
        // would only confuse.
        val late = System.currentTimeMillis() - intent.getLongExtra(ZadSpeechAlarms.EXTRA_DUE, 0L)
        if (late > LATE_MS || !ZadSpeechAlarms.showing(context, alert)) return
        val text = alert.getString("text")
        val pending = goAsync()
        ZadSpeaker.speak(
            context,
            text,
            alert.getString("language"),
            clip = if (alert.has("clip")) alert.getString("clip") else null,
            // Stops when the dose is cancelled or edited, or its notification
            // is answered or swiped away.
            wanted = {
                ZadSpeechAlarms.find(context, key)?.second?.optString("text") == text &&
                    ZadSpeechAlarms.showing(context, alert)
            },
            done = { pending.finish() },
        )
    }

    private companion object {
        const val LATE_MS = 120_000L
    }
}
