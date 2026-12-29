package cloud.agentchat.starry

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import java.io.File

class DoudizhuBgmPlayer(private val context: Context) {
    private var player: MediaPlayer? = null
    private var currentVolume: Float = 0.24f
    private var pausedByUser: Boolean = false

    @Synchronized
    fun start(bytes: ByteArray, volume: Float) {
        stop()
        if (bytes.isEmpty()) return
        currentVolume = volume.coerceIn(0f, 1f)
        pausedByUser = false
        val cacheFile = File(context.cacheDir, "doudizhu_bgm.m4a")
        if (!cacheFile.exists() || cacheFile.length() != bytes.size.toLong()) {
            cacheFile.writeBytes(bytes)
        }
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        val mediaPlayer = MediaPlayer().apply {
            setAudioAttributes(attributes)
            setDataSource(cacheFile.absolutePath)
            isLooping = true
            setVolume(currentVolume, currentVolume)
            setOnErrorListener { _, _, _ ->
                stop()
                true
            }
            prepare()
            start()
        }
        player = mediaPlayer
    }

    @Synchronized
    fun setVolume(volume: Float) {
        currentVolume = volume.coerceIn(0f, 1f)
        player?.let { p ->
            runCatching { p.setVolume(currentVolume, currentVolume) }
        }
    }

    @Synchronized
    fun pause() {
        pausedByUser = true
        player?.let { p ->
            runCatching {
                if (p.isPlaying) p.pause()
            }
        }
    }

    @Synchronized
    fun resume() {
        pausedByUser = false
        player?.let { p ->
            runCatching {
                p.setVolume(currentVolume, currentVolume)
                if (!p.isPlaying) p.start()
            }
        }
    }

    @Synchronized
    fun stop() {
        pausedByUser = false
        player?.let { p ->
            runCatching {
                if (p.isPlaying) p.stop()
            }
            runCatching { p.release() }
        }
        player = null
    }
}
