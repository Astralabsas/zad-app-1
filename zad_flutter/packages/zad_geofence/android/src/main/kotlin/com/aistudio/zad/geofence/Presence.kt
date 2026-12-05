package com.aistudio.zad.geofence

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.SystemClock

/**
 * «مين في البيت» (ZAD 7.8). قراية الـBSSID بتتنادى من Dart والتطبيق مفتوح بس (أندرويد ١٠+ محتاج صلاحية الموقع الدقيق
 * والموقع شغال). فحص الخلفية مابيقراش اسم ولا BSSID: بيشوف بس «فيه واي فاي خالص ولا لأ»، ومن غير أي صلاحية موقع.
 */
internal object Presence {
    private const val WATCH_KEY = "wifi_watch"
    const val ACTION_WIFI = "com.aistudio.zad.geofence.WIFI_CHECK"
    const val WIFI_FENCE = "zad_wifi_gone"

    fun hasWifi(context: Context): Boolean {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        @Suppress("DEPRECATION")
        return manager.allNetworks.any {
            manager.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        }
    }

    /** null لو مش متاح (من غير صلاحية أندرويد بيرجّع 02:00:00:00:00:00). */
    @Suppress("DEPRECATION")
    fun bssid(context: Context): String? {
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        val id = wifi.connectionInfo?.bssid
        return id?.takeUnless { it == "02:00:00:00:00:00" || it == "00:00:00:00:00:00" }
    }

    private fun pendingIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            2,
            Intent(context, PlaceEventReceiver::class.java).setAction(ACTION_WIFI),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /** منبّه مش دقيق كل ربع ساعة؛ أندرويد ممكن يجمّعه ويأخّره. */
    fun watch(context: Context, on: Boolean) {
        Fences.prefs(context).edit().putBoolean(WATCH_KEY, on).apply()
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (!on) {
            alarms.cancel(pendingIntent(context))
            return
        }
        alarms.setInexactRepeating(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + AlarmManager.INTERVAL_FIFTEEN_MINUTES,
            AlarmManager.INTERVAL_FIFTEEN_MINUTES,
            pendingIntent(context),
        )
    }

    fun restore(context: Context) {
        if (Fences.prefs(context).getBoolean(WATCH_KEY, false)) watch(context, true)
    }

    /** المنبّه رنّ: مفيش واي فاي ⇒ حدث واحد لـDart والمنبّه يقف. */
    fun check(context: Context) {
        if (hasWifi(context)) return
        watch(context, false)
        PlaceEventStore.get(context).append(listOf(WIFI_FENCE), "exit", System.currentTimeMillis(), null, null)
        Delivery.schedule(context)
    }
}
