package com.aistudio.zad.wrtqvx

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.CalendarContract
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.AlarmClock
import android.provider.OpenableColumns
import android.provider.Settings
import android.telephony.TelephonyManager
import android.util.Log
import java.util.Locale
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private var pendingRingtone: MethodChannel.Result? = null
    private var pendingCalendar: MethodChannel.Result? = null
    private var shareChannel: MethodChannel? = null
    private var pendingShare: Map<String, Any?>? = null
    private var linkChannel: MethodChannel? = null
    private var pendingLink: Map<String, String?>? = null

    // Every link the app takes has its own reader (readLink for zad://open,
    // app_links via supabase_flutter for reset-password). Flutter's deep
    // linking would push it as an unknown route on MaterialApp.
    override fun shouldHandleDeeplinking(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Telegram's «افتح زاد» (lib/app/link/app_link.dart): same shape as the
        // share below — a link waiting for sign-in stays here until it is taken.
        linkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/link")
            .also { channel ->
                channel.setMethodCallHandler { call, result ->
                    if (call.method != "take") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    result.success(pendingLink)
                    pendingLink = null
                }
            }
        readLink(intent)
        // Amazon links open in the Amazon Shopping app when it is installed
        // (owner, 2026-11-10), the same intent as the Telegram button; false
        // sends Dart to the browser tab it used before.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/amazon_app")
            .setMethodCallHandler { call, result ->
                val url = call.argument<String>("url")
                // SHEIN's dashboard links open in its app the same way.
                val shop = when (call.method) {
                    "open" -> "com.amazon.mShop.android.shopping"
                    "openShein" -> "com.zzkko"
                    else -> null
                }
                if (shop == null || url == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val view = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                    .setPackage(shop)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                result.success(
                    try {
                        startActivity(view)
                        true
                    } catch (e: android.content.ActivityNotFoundException) {
                        false
                    } catch (e: SecurityException) {
                        false
                    },
                )
            }
        // «شارك لزاد» (lib/app/share/share_intake.dart): Dart takes the share
        // when the shell is up, and is told "shared" when one arrives while it
        // runs. A share waiting for sign-in stays here until it is taken.
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/share")
            .also { channel ->
                channel.setMethodCallHandler { call, result ->
                    if (call.method != "take") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    result.success(pendingShare)
                    pendingShare = null
                }
            }
        readShare(intent)
        // Kotlin's AssistantAlertsScreen «صوت الإشعارات»: the system's own
        // notification-sound picker, and the picked sound's display title.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/ringtone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "alarmVolume" -> result.success(
                        (getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager)
                            .getStreamVolume(android.media.AudioManager.STREAM_ALARM),
                    )
                    "pick" -> {
                        getSharedPreferences(RINGTONE_PREFS, MODE_PRIVATE).edit().clear().apply()
                        val existing = call.argument<String>("existing")?.let(Uri::parse)
                            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, call.argument<String>("title"))
                            // No «silent»: it comes back as a null uri, which means the
                            // phone's own alarm tone — a loud answer to a quiet pick.
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, existing)
                        }
                        pendingRingtone?.success(mapOf("cancelled" to true))
                        pendingRingtone = result
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, RINGTONE_REQUEST)
                        } catch (_: android.content.ActivityNotFoundException) {
                            pendingRingtone = null
                            result.success(mapOf("cancelled" to true, "unavailable" to true))
                        } catch (_: SecurityException) {
                            pendingRingtone = null
                            result.success(mapOf("cancelled" to true, "unavailable" to true))
                        }
                    }
                    "takePending" -> {
                        val prefs = getSharedPreferences(RINGTONE_PREFS, MODE_PRIVATE)
                        if (!prefs.getBoolean(RINGTONE_PENDING, false)) {
                            result.success(null)
                        } else {
                            val uri = prefs.getString(RINGTONE_URI, null)
                            prefs.edit().clear().apply()
                            result.success(mapOf("uri" to uri))
                        }
                    }
                    "title" -> {
                        val uri = call.argument<String>("uri")?.let(Uri::parse)
                            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        val title = try {
                            RingtoneManager.getRingtone(this, uri)?.getTitle(this)
                        } catch (e: Exception) {
                            null
                        }
                        result.success(title)
                    }
                    else -> result.notImplemented()
                }
            }
        // The companion's sounds (lib/features/orb/application/pet_sound.dart):
        // Dart synthesises the PCM, this plays it exactly the way the Kotlin
        // app's ZadCutePetSoundFx does — a static AudioTrack on a daemon thread,
        // released once the clip has had time to finish.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/pet_sound")
            .setMethodCallHandler { call, result ->
                if (call.method != "play") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val pcm = call.argument<ByteArray>("pcm")
                val sampleRate = call.argument<Int>("sampleRate") ?: 44100
                if (pcm == null || pcm.isEmpty()) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                playPcm(pcm, sampleRate)
                result.success(null)
            }
        // Back on the home screen hides the app instead of finishing the
        // activity: finishing threw the Flutter engine away, so every return
        // went through the splash again (owner, 2026-09-29).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/app")
            .setMethodCallHandler { call, result ->
                if (call.method != "background") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                result.success(moveTaskToBack(true))
            }
        // Battery optimisation without REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
        // (lib/shared/bank/data/battery_settings.dart): Play rejects that
        // permission, so Zad reads the state and opens the system's list,
        // where the customer switches Zad off themselves. Neither needs it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/battery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "unrestricted" -> result.success(
                        (getSystemService(Context.POWER_SERVICE) as? PowerManager)
                            ?.isIgnoringBatteryOptimizations(packageName),
                    )
                    "openSettings" -> result.success(
                        openFirst(
                            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
                        ),
                    )
                    // The phone's maker, lower case: Dart decides whether an
                    // autostart page exists for it (rescue card, P1.8).
                    "manufacturer" -> result.success(Build.MANUFACTURER.lowercase(Locale.US))
                    "openAutostart" -> result.success(openAutostart())
                    else -> result.notImplemented()
                }
            }
        // The phone's own alarm & timer (ZAD_PLAN 1.14, 8.4): zad-brain asks,
        // Dart sends alarm or timer args, and the clock app sets it without
        // opening (EXTRA_SKIP_UI). False when no clock app handles it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAlarm" -> {
                        val hour = call.argument<Int>("hour")
                        val minute = call.argument<Int>("minute")
                        if (hour == null || minute == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(AlarmClock.ACTION_SET_ALARM)
                            .putExtra(AlarmClock.EXTRA_HOUR, hour)
                            .putExtra(AlarmClock.EXTRA_MINUTES, minute)
                            .putExtra(
                                AlarmClock.EXTRA_MESSAGE,
                                call.argument<String>("label") ?: "",
                            )
                            .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
                        val days = call.argument<List<Int>>("days")
                        if (!days.isNullOrEmpty()) {
                            intent.putIntegerArrayListExtra(
                                AlarmClock.EXTRA_DAYS,
                                ArrayList(days),
                            )
                        }
                        val ringtone = call.argument<String>("ringtone")?.takeIf { it.isNotBlank() }
                        if (ringtone != null) {
                            intent.putExtra(AlarmClock.EXTRA_RINGTONE, ringtone)
                        }
                        result.success(startClockIntent(intent))
                    }
                    "setTimer" -> {
                        val raw = call.argument<Int>("durationSeconds")
                            ?: call.argument<Int>("seconds")
                        if (raw == null || raw < 1) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val seconds = raw.coerceIn(1, 86_400)
                        val label = call.argument<String>("label")?.trim()
                        val intent = Intent(AlarmClock.ACTION_SET_TIMER)
                            .putExtra(AlarmClock.EXTRA_LENGTH, seconds)
                            .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
                        if (!label.isNullOrEmpty()) {
                            intent.putExtra(AlarmClock.EXTRA_MESSAGE, label)
                        }
                        result.success(startClockIntent(intent))
                    }
                    else -> result.notImplemented()
                }
            }
        // Sentences to say when an alarm rings with the app closed
        // (lib/shared/alerts/data/spoken_alerts.dart, ZadSpeakReceiver.kt).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/speak")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "replace" -> {
                        val group = call.argument<String>("group")
                        val alerts = call.argument<List<Map<String, Any?>>>("alerts")
                        if (group == null || alerts == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        ZadSpeechAlarms.replace(applicationContext, group, alerts)
                        result.success(true)
                    }
                    "clear" -> {
                        ZadSpeechAlarms.clear(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        // L3: the next [days] days of the device calendar, or null when the
        // permission is missing or anything fails. Declined and deleted events are left out.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/calendar")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "upcoming" -> result.success(upcomingCalendar(call.argument<Int>("days") ?: 14))
                    "access" -> result.success(if (mayReadCalendar()) "granted" else "denied")
                    "request" -> if (mayReadCalendar()) {
                        result.success("granted")
                    } else {
                        pendingCalendar?.success("denied")
                        pendingCalendar = result
                        requestPermissions(arrayOf(android.Manifest.permission.READ_CALENDAR), CALENDAR_REQUEST)
                    }
                    else -> result.notImplemented()
                }
            }
        // Kotlin's TravelDetector.detectCurrentCountryCode: the network's
        // country (right while roaming, unlike the SIM's), else the locale's.
        // networkCountry is the network's country alone, or null (Wi-Fi only, no
        // SIM): the trip zad-brain is told about (docs/agent/ZAD_LIVING_BRAIN.md
        // slice 6) must not come from a phone set to English (US) in Cairo.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zad/travel")
            .setMethodCallHandler { call, result ->
                if (call.method != "detectCountry" && call.method != "networkCountry") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val networkIso = try {
                    (getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager)
                        ?.networkCountryIso?.takeIf { it.isNotBlank() }
                } catch (e: Exception) {
                    null
                }
                val code = if (call.method == "networkCountry") {
                    networkIso
                } else {
                    networkIso ?: Locale.getDefault().country.takeIf { it.isNotBlank() }
                }
                result.success(code?.uppercase(Locale.US))
            }
    }

    private fun mayReadCalendar(): Boolean =
        checkSelfPermission(android.Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CALENDAR_REQUEST) return
        // After a refusal the system says whether it would still ask again; an empty result = the dialog was interrupted.
        pendingCalendar?.success(
            when {
                mayReadCalendar() -> "granted"
                grantResults.isEmpty() ||
                    shouldShowRequestPermissionRationale(android.Manifest.permission.READ_CALENDAR) -> "denied"
                else -> "blocked"
            },
        )
        pendingCalendar = null
    }

    private fun upcomingCalendar(days: Int): List<Map<String, Any?>>? {
        return try {
            if (!mayReadCalendar()) return null
            val now = System.currentTimeMillis()
            val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
            android.content.ContentUris.appendId(builder, now)
            android.content.ContentUris.appendId(builder, now + days * 86_400_000L)
            val out = ArrayList<Map<String, Any?>>()
            contentResolver.query(
                builder.build(),
                arrayOf(
                    CalendarContract.Instances.EVENT_ID,
                    CalendarContract.Instances.BEGIN,
                    CalendarContract.Instances.TITLE,
                    CalendarContract.Instances.EVENT_LOCATION,
                ),
                "(${CalendarContract.Instances.SELF_ATTENDEE_STATUS} IS NULL OR ${CalendarContract.Instances.SELF_ATTENDEE_STATUS} != ${CalendarContract.Attendees.ATTENDEE_STATUS_DECLINED})" +
                    " AND ${CalendarContract.Events.DELETED} = 0",
                null,
                "${CalendarContract.Instances.BEGIN} ASC",
            )?.use { c ->
                while (c.moveToNext() && out.size < 200) {
                    val begin = c.getLong(1)
                    out.add(
                        mapOf(
                            "ref" to "${c.getLong(0)}:$begin",
                            "title" to c.getString(2),
                            "begin" to begin,
                            "location" to c.getString(3),
                        ),
                    )
                }
            }
            out
        } catch (e: Exception) {
            null
        }
    }

    private fun startClockIntent(intent: Intent): Boolean {
        if (intent.resolveActivity(packageManager) == null) return false
        return try {
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    // The app is in front: the dose was opened, answered or snoozed (both
    // buttons bring it up), so the voice stops.
    override fun onResume() {
        super.onResume()
        ZadSpeaker.stop()
    }

    override fun onNewIntent(intent: Intent) {
        // Plugins and a recreated activity read the current intent.
        setIntent(intent)
        super.onNewIntent(intent)
        readShare(intent)
        readLink(intent)
    }

    /**
     * The maker's own «autostart» page (Xiaomi, Oppo/Realme, Vivo, Huawei/Honor),
     * by known component; any other maker, or a ROM that moved it, lands on
     * the app's details page. True when some page opened.
     */
    private fun openAutostart(): Boolean {
        fun component(pkg: String, cls: String) =
            Intent().setClassName(pkg, cls).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val maker = Build.MANUFACTURER.lowercase(Locale.US)
        val own: List<Intent> = when {
            maker.contains("xiaomi") || maker.contains("redmi") || maker.contains("poco") -> listOf(
                component("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            )
            maker.contains("oppo") || maker.contains("realme") || maker.contains("oneplus") -> listOf(
                component("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
                component("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
                component("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            )
            maker.contains("vivo") || maker.contains("iqoo") -> listOf(
                component("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
                component("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            )
            maker.contains("huawei") || maker.contains("honor") -> listOf(
                component("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                component("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            )
            else -> emptyList()
        }
        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        return openFirst(*own.toTypedArray(), details)
    }

    /** Starts the first of [intents] some activity takes; false when none does. */
    private fun openFirst(vararg intents: Intent): Boolean {
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (e: android.content.ActivityNotFoundException) {
                // The next one.
            } catch (e: SecurityException) {
                // The next one.
            }
        }
        return false
    }

    private fun isAppLink(intent: Intent?): Boolean =
        intent?.action == Intent.ACTION_VIEW && intent.data?.scheme == "zad" && intent.data?.host == "open"

    /** Marked so a recreated activity does not open the same link twice. */
    private fun readLink(intent: Intent?) {
        if (!isAppLink(intent) || intent!!.getBooleanExtra(LINK_TAKEN, false)) return
        intent.putExtra(LINK_TAKEN, true)
        val data = intent.data ?: return
        val to = data.getQueryParameter("to") ?: return
        pendingLink = mapOf("to" to to, "code" to data.getQueryParameter("code"))
        linkChannel?.invokeMethod("link", null)
    }

    /**
     * An ACTION_SEND from another app: its text as is, or its file copied into
     * the cache — the content URI's read grant is not meant to outlive the
     * share, and Dart reads a path. Copied off the main thread; marked so a
     * recreated activity does not take the same share twice.
     */
    private fun readShare(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND || intent.getBooleanExtra(SHARE_TAKEN, false)) return
        intent.putExtra(SHARE_TAKEN, true)
        val stream: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (stream == null) {
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()
            if (!text.isNullOrEmpty()) deliverShare(mapOf("text" to text.take(MAX_SHARED_TEXT)))
            return
        }
        // «Dirty stream» (فحص الأمان ١٤/١١): أي تطبيق تاني يقدر يبعت SEND بـ file:///data/data/<احنا>/… أو
        // content:// من provider بتاعنا إحنا، وكنا هننسخ ملفاتنا الخاصة (الجلسة مثلاً) كأنها حاجة اتشاركت.
        // المشاركة الحقيقية دايماً content:// من تطبيق تاني.
        if (!isForeignContent(stream)) {
            Log.w("ZadShare", "rejected shared uri: scheme=${stream.scheme} authority=${stream.authority}")
            return
        }
        val mime = intent.type
        Thread {
            val item = copyShared(stream, mime)
            runOnUiThread { deliverShare(item) }
        }.apply { isDaemon = true }.start()
    }

    private fun isForeignContent(uri: Uri): Boolean {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
        val authority = uri.authority ?: return false
        return authority != packageName && !authority.startsWith("$packageName.")
    }

    private fun deliverShare(item: Map<String, Any?>) {
        pendingShare = item
        shareChannel?.invokeMethod("shared", null)
    }

    private fun copyShared(uri: Uri, mime: String?): Map<String, Any?> = try {
        var name: String? = null
        var size = -1L
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)
            ?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val s = c.getColumnIndex(OpenableColumns.SIZE)
                    if (n >= 0 && !c.isNull(n)) name = c.getString(n)
                    if (s >= 0 && !c.isNull(s)) size = c.getLong(s)
                }
            }
        val safeName = (name ?: "shared").replace(Regex("[/\\\\:]"), "_").take(100)
        if (size > MAX_SHARED_BYTES) {
            mapOf("tooLarge" to true, "name" to safeName, "mime" to mime)
        } else {
            val dir = File(cacheDir, "shared").apply {
                deleteRecursively()
                mkdirs()
            }
            val target = File(dir, safeName)
            var copied = 0L
            val input = contentResolver.openInputStream(uri) ?: throw IllegalStateException("no stream")
            input.use { inp ->
                target.outputStream().use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = inp.read(buf)
                        if (n < 0) break
                        copied += n
                        if (copied > MAX_SHARED_BYTES) break
                        out.write(buf, 0, n)
                    }
                }
            }
            if (copied > MAX_SHARED_BYTES) {
                target.delete()
                mapOf("tooLarge" to true, "name" to safeName, "mime" to mime)
            } else {
                mapOf("path" to target.absolutePath, "name" to safeName, "mime" to mime)
            }
        }
    } catch (e: Exception) {
        Log.w("ZadShare", "could not copy the share: ${e.message}")
        mapOf("failed" to true)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != RINGTONE_REQUEST) return
        val picked: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }
        val result = pendingRingtone
        if (result != null) {
            pendingRingtone = null
            if (resultCode != RESULT_OK) {
                result.success(mapOf("cancelled" to true))
                return
            }
            result.success(mapOf("cancelled" to false, "uri" to picked?.toString()))
            return
        }
        // Activity was recreated while the picker was open; keep the pick for Dart.
        if (resultCode == RESULT_OK) {
            getSharedPreferences(RINGTONE_PREFS, MODE_PRIVATE).edit()
                .putBoolean(RINGTONE_PENDING, true)
                .putString(RINGTONE_URI, picked?.toString())
                .apply()
        }
    }

    private fun playPcm(pcm: ByteArray, sampleRate: Int) {
        Thread {
            var track: AudioTrack? = null
            try {
                track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(
                        maxOf(
                            pcm.size,
                            AudioTrack.getMinBufferSize(
                                sampleRate,
                                AudioFormat.CHANNEL_OUT_MONO,
                                AudioFormat.ENCODING_PCM_16BIT
                            )
                        )
                    )
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(pcm, 0, pcm.size)
                track.play()
                Thread.sleep((pcm.size / 2) * 1000L / sampleRate + 80)
            } catch (e: Exception) {
                Log.w("ZadPetSound", "play failed: ${e.message}")
            } finally {
                try {
                    track?.release()
                } catch (_: Exception) {
                }
            }
        }.apply { isDaemon = true }.start()
    }

    private companion object {
        const val RINGTONE_REQUEST = 4711
        const val CALENDAR_REQUEST = 4712
        const val RINGTONE_PREFS = "zad_ringtone"
        const val RINGTONE_PENDING = "pending"
        const val RINGTONE_URI = "uri"
        const val SHARE_TAKEN = "zad_share_taken"
        const val LINK_TAKEN = "zad_link_taken"
        const val MAX_SHARED_TEXT = 4000
        // The statement import's own cap (statement_import_screen.dart).
        const val MAX_SHARED_BYTES = 10L * 1024 * 1024
    }
}
