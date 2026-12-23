package com.aistudio.zad.wrtqvx

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/**
 * Says one sentence with the phone's own on-device voice, over an alarm that
 * is already ringing. Knows nothing about what rings or why: any alert type
 * can call it. It never touches the ring, and whatever fails it just ends.
 * Main thread only.
 */
object ZadSpeaker {
    private var current: Session? = null

    /**
     * [wanted] is asked twice a second; false stops the speech. [done] runs
     * exactly once, within [CUTOFF_MS] — a broadcast has about ten seconds.
     */
    fun speak(
        context: Context,
        text: String,
        language: String,
        wanted: () -> Boolean,
        done: () -> Unit,
    ) {
        stop()
        Session(context.applicationContext, text, language, wanted, done)
            .also { current = it }
            .start()
    }

    fun stop() {
        current?.end()
    }

    private const val CUTOFF_MS = 8_000L
    private const val WATCH_MS = 500L
    private const val UTTERANCE = "zad_alert"

    private class Session(
        // The application's context: a receiver's own may not bind a service,
        // which is what TextToSpeech does.
        private val app: Context,
        private val text: String,
        private val language: String,
        private val wanted: () -> Boolean,
        private val done: () -> Unit,
    ) {
        private val main = Handler(Looper.getMainLooper())
        private val audio = app.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        private val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        private var tts: TextToSpeech? = null
        private var focus: AudioFocusRequest? = null
        private var over = false
        private val cutoff = Runnable { end() }
        private val watch = object : Runnable {
            override fun run() {
                if (wanted()) main.postDelayed(this, WATCH_MS) else end()
            }
        }

        fun start() {
            main.postDelayed(cutoff, CUTOFF_MS)
            main.postDelayed(watch, WATCH_MS)
            try {
                // Posted: a failed init can call back inside the constructor.
                tts = TextToSpeech(app) { status -> main.post { ready(status) } }
            } catch (e: Exception) {
                end()
            }
        }

        private fun ready(status: Int) {
            if (over) return
            val engine = tts
            if (engine == null || status != TextToSpeech.SUCCESS) {
                end()
                return
            }
            try {
                val locale = Locale.forLanguageTag(language.replace('_', '-'))
                // No voice for the language: the ring is all there is.
                if (engine.setLanguage(locale) < TextToSpeech.LANG_AVAILABLE || !useOfflineVoice(engine, locale)) {
                    end()
                    return
                }
                engine.setAudioAttributes(attributes)
                engine.setOnUtteranceProgressListener(listener())
                requestFocus()
                if (engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, UTTERANCE) != TextToSpeech.SUCCESS) end()
            } catch (e: Exception) {
                end()
            }
        }

        // The sentence may name a medicine: it does not leave the phone.
        private fun useOfflineVoice(engine: TextToSpeech, locale: Locale): Boolean {
            if (engine.voice?.isNetworkConnectionRequired != true) return true
            val offline = engine.voices?.firstOrNull {
                it.locale.language == locale.language &&
                    !it.isNetworkConnectionRequired &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
            } ?: return false
            return engine.setVoice(offline) == TextToSpeech.SUCCESS
        }

        private fun listener() = object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}

            override fun onDone(utteranceId: String?) {
                main.post { end() }
            }

            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                main.post { end() }
            }

            override fun onError(utteranceId: String?, errorCode: Int) {
                main.post { end() }
            }
        }

        // Asks others to lower themselves. Refused (Android 15+ from the
        // background) is not a reason to stay quiet.
        private fun requestFocus() {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(attributes)
                    .build()
                focus = request
                audio.requestAudioFocus(request)
            } else {
                @Suppress("DEPRECATION")
                audio.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            }
        }

        private fun releaseFocus() {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focus?.let { audio.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                audio.abandonAudioFocus(null)
            }
        }

        fun end() {
            if (over) return
            over = true
            main.removeCallbacks(cutoff)
            main.removeCallbacks(watch)
            try {
                tts?.stop()
                tts?.shutdown()
                releaseFocus()
            } catch (e: Exception) {
                // An engine that died under us: nothing left to release.
            }
            tts = null
            if (current === this) current = null
            done()
        }
    }
}
