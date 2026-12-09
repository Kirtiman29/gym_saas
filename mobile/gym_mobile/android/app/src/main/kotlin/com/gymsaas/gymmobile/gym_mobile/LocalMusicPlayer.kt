package com.gymsaas.gymmobile.gym_mobile

import android.content.ContentUris
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.provider.MediaStore

data class LocalSong(
    val id: Long,
    val title: String,
    val artist: String,
    val durationMs: Long,
    val uriString: String
)

/**
 * In-app local audio player & MediaStore library scanner so users can browse
 * and play music files stored on their phone directly inside OnyxFit without switching apps.
 */
object LocalMusicPlayer {
    const val LOCAL_PACKAGE = "onyxfit.local"
    const val LOCAL_APP_NAME = "Phone Music Library"

    private var mediaPlayer: MediaPlayer? = null
    private var songs: List<LocalSong> = emptyList()
    private var currentIndex: Int = -1
    private var isPlayingState: Boolean = false
    private var onStateChanged: (() -> Unit)? = null
    private var audioFocusRequest: AudioFocusRequest? = null

    fun setStateListener(listener: (() -> Unit)?) {
        onStateChanged = listener
    }

    fun isActive(): Boolean = currentIndex in songs.indices && mediaPlayer != null

    fun isPlaying(): Boolean = isPlayingState && (mediaPlayer?.isPlaying == true)

    fun scanSongs(context: Context): List<LocalSong> {
        val list = mutableListOf<LocalSong>()
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }

        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.IS_MUSIC
        )

        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= 5000"
        val sortOrder = "${MediaStore.Audio.Media.TITLE} ASC"

        try {
            context.contentResolver.query(
                collection,
                projection,
                selection,
                null,
                sortOrder
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val durCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val title = cursor.getString(titleCol)?.takeIf { it.isNotBlank() } ?: "Unknown Track"
                    val rawArtist = cursor.getString(artistCol)
                    val artist = if (rawArtist.isNullOrBlank() || rawArtist == "<unknown>") "Local Audio" else rawArtist
                    val duration = cursor.getLong(durCol)
                    val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)

                    list.add(
                        LocalSong(
                            id = id,
                            title = title,
                            artist = artist,
                            durationMs = duration,
                            uriString = uri.toString()
                        )
                    )
                }
            }
        } catch (_: SecurityException) {
            // Audio permission not granted yet
        } catch (_: Exception) {
        }

        songs = list
        return list
    }

    fun getSongsAsMaps(context: Context): List<Map<String, Any?>> {
        val loaded = if (songs.isEmpty()) scanSongs(context) else songs
        return loaded.map { song ->
            mapOf(
                "id" to song.id.toString(),
                "title" to song.title,
                "artist" to song.artist,
                "durationMs" to song.durationMs,
                "uri" to song.uriString
            )
        }
    }

    fun playSongById(context: Context, songId: String): Boolean {
        if (songs.isEmpty()) scanSongs(context)
        val idx = songs.indexOfFirst { it.id.toString() == songId }
        if (idx == -1) return false
        return startAtIndex(context, idx)
    }

    fun play(context: Context): Boolean {
        if (songs.isEmpty()) scanSongs(context)
        if (songs.isEmpty()) return false

        val mp = mediaPlayer
        if (mp != null && currentIndex in songs.indices) {
            requestFocus(context)
            mp.start()
            isPlayingState = true
            onStateChanged?.invoke()
            return true
        }
        return startAtIndex(context, if (currentIndex in songs.indices) currentIndex else 0)
    }

    fun pause(): Boolean {
        val mp = mediaPlayer ?: return false
        if (mp.isPlaying) {
            mp.pause()
        }
        isPlayingState = false
        onStateChanged?.invoke()
        return true
    }

    fun playPause(context: Context): Boolean {
        return if (isPlaying()) pause() else play(context)
    }

    fun next(context: Context): Boolean {
        if (songs.isEmpty()) scanSongs(context)
        if (songs.isEmpty()) return false
        val nextIdx = if (currentIndex + 1 < songs.size) currentIndex + 1 else 0
        return startAtIndex(context, nextIdx)
    }

    fun previous(context: Context): Boolean {
        if (songs.isEmpty()) scanSongs(context)
        if (songs.isEmpty()) return false
        val prevIdx = if (currentIndex - 1 >= 0) currentIndex - 1 else songs.size - 1
        return startAtIndex(context, prevIdx)
    }

    fun currentSnapshot(): Map<String, Any?>? {
        if (currentIndex !in songs.indices) return null
        val song = songs[currentIndex]
        return mapOf(
            "hasSession" to true,
            "isPlaying" to isPlaying(),
            "title" to song.title,
            "artist" to song.artist,
            "packageName" to LOCAL_PACKAGE,
            "appName" to LOCAL_APP_NAME,
            "albumArt" to null
        )
    }

    fun release(context: Context? = null) {
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
        isPlayingState = false
        if (context != null) {
            abandonFocus(context)
        }
    }

    fun stopAndClear(context: Context) {
        release(context)
        currentIndex = -1
    }

    private fun startAtIndex(context: Context, index: Int): Boolean {
        if (index !in songs.indices) return false
        val song = songs[index]
        return try {
            mediaPlayer?.release()
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(context.applicationContext, Uri.parse(song.uriString))
                prepare()
                setOnCompletionListener {
                    next(context.applicationContext)
                }
            }
            requestFocus(context)
            player.start()
            mediaPlayer = player
            currentIndex = index
            isPlayingState = true
            onStateChanged?.invoke()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun requestFocus(context: Context) {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = audioFocusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .build()
                .also { audioFocusRequest = it }
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
    }

    private fun abandonFocus(context: Context) {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
    }
}
