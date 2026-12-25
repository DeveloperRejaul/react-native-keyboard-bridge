package com.reactnativecustomkeyboard

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin
import kotlin.random.Random

/**
 * Key-click sounds and key vibration, shared by the host app (for previews) and the keyboard.
 * The clicks are synthesised here (short decaying tones/noise bursts), written once as small
 * WAV files in the cache dir and played through a [SoundPool] for low latency.
 */
internal object KeySound {
  private const val RATE = 44100
  private var pool: SoundPool? = null
  private val ids = HashMap<String, Int>()
  // Filled from SoundPool's callback thread, read from the native-modules threads.
  private val ready: MutableSet<Int> = ConcurrentHashMap.newKeySet()

  private fun envelope(t: Double, attack: Double, decay: Double) =
      (if (t < attack) t / attack else 1.0) * exp(-t / decay)

  private fun synth(id: String): ShortArray {
    val ms = when (id) { "water" -> 160; "bubble" -> 120; "type" -> 120; "mech" -> 110; else -> 90 }
    val n = RATE * ms / 1000
    val rnd = Random(7)
    val out = ShortArray(n)
    for (i in 0 until n) {
      val t = i.toDouble() / RATE
      val v = when (id) {
        "soft" -> sin(2 * PI * 520 * t) * envelope(t, 0.004, 0.022) * 0.7
        "mech" ->
            (rnd.nextDouble(-1.0, 1.0) * exp(-t / 0.004) * 0.7) +
                sin(2 * PI * 300 * t) * exp(-t / 0.03) * 0.6 +
                (if (t > 0.045) rnd.nextDouble(-1.0, 1.0) * exp(-(t - 0.045) / 0.005) * 0.5 else 0.0)
        "type" ->
            (rnd.nextDouble(-1.0, 1.0) * exp(-t / 0.006) * 0.8) +
                sin(2 * PI * 1500 * t) * exp(-t / 0.012) * 0.3 +
                (if (t > 0.03) rnd.nextDouble(-1.0, 1.0) * exp(-(t - 0.03) / 0.009) * 0.6 else 0.0)
        "bubble" -> {
          val f = 400 + 900 * (t / 0.08).coerceAtMost(1.0)
          sin(2 * PI * f * t) * envelope(t, 0.003, 0.03) * 0.8
        }
        "water" -> {
          val f = 1100 - 700 * (t / 0.12).coerceAtMost(1.0)
          sin(2 * PI * f * t) * envelope(t, 0.002, 0.05) * 0.8
        }
        else -> // classic
          sin(2 * PI * 1800 * t) * exp(-t / 0.012) * 0.6 + rnd.nextDouble(-1.0, 1.0) * exp(-t / 0.003) * 0.4
      }
      out[i] = (v.coerceIn(-1.0, 1.0) * 32000).toInt().toShort()
    }
    return out
  }

  private fun writeWav(file: File, pcm: ShortArray) {
    val data = ByteBuffer.allocate(pcm.size * 2).order(ByteOrder.LITTLE_ENDIAN)
    pcm.forEach { data.putShort(it) }
    val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
    header.put("RIFF".toByteArray()).putInt(36 + data.capacity()).put("WAVE".toByteArray())
    header.put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1).putInt(RATE)
    header.putInt(RATE * 2).putShort(2).putShort(16)
    header.put("data".toByteArray()).putInt(data.capacity())
    FileOutputStream(file).use { it.write(header.array()); it.write(data.array()) }
  }

  @Synchronized
  private fun soundFor(context: Context, id: String): Int? {
    val p =
        pool
            ?: SoundPool.Builder()
                .setMaxStreams(6)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build())
                .build()
                .also { created ->
                  created.setOnLoadCompleteListener { _, sid, status -> if (status == 0) ready.add(sid) }
                  pool = created
                }
    ids[id]?.let { return it }
    val file = File(context.applicationContext.cacheDir, "keyboard-bridge-key-$id.wav")
    if (!file.exists()) writeWav(file, synth(id))
    val sid = p.load(file.absolutePath, 1)
    ids[id] = sid
    return sid
  }

  private fun audible(context: Context, respectSilent: Boolean): Boolean {
    if (!respectSilent) return true
    val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return true
    return am.ringerMode == AudioManager.RINGER_MODE_NORMAL
  }

  fun play(context: Context, id: String, volume: Float, rate: Float, respectSilent: Boolean) {
    if (volume <= 0f || !audible(context, respectSilent)) return
    val sid = soundFor(context, id) ?: return
    // First call only starts loading; the click is skipped until it is ready (a few ms).
    if (!ready.contains(sid)) return
    pool?.play(sid, volume.coerceIn(0f, 1f), volume.coerceIn(0f, 1f), 1, 0, rate.coerceIn(0.5f, 2f))
  }

  /** Loads a sound ahead of the first keypress so even the first click is heard. */
  fun preload(context: Context, id: String) {
    soundFor(context, id)
  }

  fun vibrate(context: Context, ms: Int, amplitude: Int, respectSilent: Boolean) {
    if (ms <= 0) return
    if (respectSilent) {
      val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
      if (am != null && am.ringerMode == AudioManager.RINGER_MODE_SILENT) return
    }
    val v: Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        else @Suppress("DEPRECATION") (context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator)
    if (v == null || !v.hasVibrator()) return
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      v.vibrate(VibrationEffect.createOneShot(ms.toLong(), amplitude.coerceIn(1, 255)))
    } else {
      @Suppress("DEPRECATION") v.vibrate(ms.toLong())
    }
  }
}
