package com.gymsaas.gymmobile.gym_mobile

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.notification.NotificationListenerService
import java.io.ByteArrayOutputStream

/**
 * Listens to active system MediaSessions (Spotify, YT Music, JioSaavn, Apple Music, etc.)
 * so OnyxFit RunningScreen can display live track info and send Play/Pause/Next/Prev controls.
 */
class RunMusicNotificationListener : NotificationListenerService() {

    companion object {
        private val mainHandler = Handler(Looper.getMainLooper())
        private var sessionManager: MediaSessionManager? = null
        private var sessionsListener: MediaSessionManager.OnActiveSessionsChangedListener? = null
        private val activeControllers = mutableListOf<MediaController>()
        private val controllerCallbacks = mutableMapOf<MediaController, MediaController.Callback>()

        @Volatile
        var preferredPackage: String? = null

        @Volatile
        private var eventCallback: ((Map<String, Any?>) -> Unit)? = null

        fun setEventCallback(context: Context, callback: ((Map<String, Any?>) -> Unit)?) {
            eventCallback = callback
            if (callback != null && isNotificationAccessGranted(context)) {
                attachSessionObserver(context.applicationContext)
                emitSnapshot(context.applicationContext)
            }
        }

        fun isNotificationAccessGranted(context: Context): Boolean {
            return try {
                val component = ComponentName(context, RunMusicNotificationListener::class.java)
                val flat = Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners"
                ) ?: return false
                flat.split(":").any {
                    ComponentName.unflattenFromString(it) == component
                }
            } catch (_: Exception) {
                false
            }
        }

        fun attachSessionObserver(context: Context) {
            if (!isNotificationAccessGranted(context)) return
            try {
                val manager = context.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
                    ?: return
                val component = ComponentName(context, RunMusicNotificationListener::class.java)

                if (sessionsListener == null) {
                    val listener = MediaSessionManager.OnActiveSessionsChangedListener { controllers ->
                        updateControllers(context, controllers ?: emptyList())
                    }
                    sessionsListener = listener
                    sessionManager = manager
                    manager.addOnActiveSessionsChangedListener(listener, component, mainHandler)
                }

                val current = manager.getActiveSessions(component)
                updateControllers(context, current)
            } catch (_: SecurityException) {
                // Notification access revoked
            } catch (_: Exception) {
            }
        }

        fun detachSessionObserver() {
            try {
                sessionsListener?.let { sessionManager?.removeOnActiveSessionsChangedListener(it) }
                sessionsListener = null
                clearControllerCallbacks()
            } catch (_: Exception) {
            }
        }

        private fun clearControllerCallbacks() {
            for ((controller, callback) in controllerCallbacks) {
                try {
                    controller.unregisterCallback(callback)
                } catch (_: Exception) {
                }
            }
            controllerCallbacks.clear()
            activeControllers.clear()
        }

        private fun updateControllers(context: Context, controllers: List<MediaController>) {
            mainHandler.post {
                clearControllerCallbacks()
                activeControllers.addAll(controllers)
                for (controller in controllers) {
                    val cb = object : MediaController.Callback() {
                        override fun onPlaybackStateChanged(state: PlaybackState?) {
                            emitSnapshot(context)
                        }

                        override fun onMetadataChanged(metadata: MediaMetadata?) {
                            emitSnapshot(context)
                        }

                        override fun onQueueChanged(queue: MutableList<android.media.session.MediaSession.QueueItem>?) {
                            emitSnapshot(context)
                        }
                    }
                    controllerCallbacks[controller] = cb
                    controller.registerCallback(cb, mainHandler)
                }
                emitSnapshot(context)
            }
        }

        fun getBestActiveController(context: Context, preferredPkg: String? = preferredPackage): MediaController? {
            if (!isNotificationAccessGranted(context)) return null
            val controllers = try {
                val manager = context.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
                    ?: return null
                val component = ComponentName(context, RunMusicNotificationListener::class.java)
                manager.getActiveSessions(component)
            } catch (_: Exception) {
                activeControllers.toList()
            }
            if (controllers.isEmpty()) return null

            // 1. If a specific external music app is preferred, match ONLY that package
            if (!preferredPkg.isNullOrBlank()) {
                val preferredPlaying = controllers.firstOrNull {
                    it.packageName == preferredPkg && it.playbackState?.state == PlaybackState.STATE_PLAYING
                }
                if (preferredPlaying != null) return preferredPlaying

                return controllers.firstOrNull { it.packageName == preferredPkg }
            }

            // 2. Otherwise pick whichever session is actively playing
            return controllers.firstOrNull {
                it.playbackState?.state == PlaybackState.STATE_PLAYING
            } ?: controllers.firstOrNull()
        }

        fun getQueueItems(context: Context, preferredPkg: String? = preferredPackage): List<Map<String, Any?>> {
            val controller = getBestActiveController(context, preferredPkg) ?: return emptyList()
            val queue = try {
                controller.queue
            } catch (_: Exception) {
                null
            } ?: return emptyList()

            return queue.take(40).mapNotNull { item ->
                val desc = item.description
                val title = desc.title?.toString()?.takeIf { it.isNotBlank() } ?: return@mapNotNull null
                val artist = desc.subtitle?.toString() ?: ""
                mapOf(
                    "id" to item.queueId.toString(),
                    "title" to title,
                    "artist" to artist,
                    "durationMs" to 0
                )
            }
        }

        fun skipToQueueItem(context: Context, queueIdStr: String, preferredPkg: String? = preferredPackage): Boolean {
            val queueId = queueIdStr.toLongOrNull() ?: return false
            val controller = getBestActiveController(context, preferredPkg) ?: return false
            controller.transportControls.skipToQueueItem(queueId)
            mainHandler.postDelayed({ emitSnapshot(context) }, 250)
            return true
        }

        fun buildSnapshot(
            context: Context,
            preferredPkg: String? = preferredPackage,
            needsAppWake: Boolean = false
        ): Map<String, Any?> {
            if (preferredPkg == LocalMusicPlayer.LOCAL_PACKAGE ||
                (preferredPkg.isNullOrBlank() && LocalMusicPlayer.isPlaying())
            ) {
                val local = LocalMusicPlayer.currentSnapshot()
                if (local != null) return local
            }
            val controller = getBestActiveController(context, preferredPkg)
            if (controller == null) {
                return mapOf(
                    "hasSession" to false,
                    "isPlaying" to false,
                    "needsAppWake" to needsAppWake,
                    "title" to null,
                    "artist" to null,
                    "packageName" to preferredPkg,
                    "appName" to preferredPkg?.let { resolveAppName(context, it) },
                    "albumArt" to null
                )
            }

            val meta = controller.metadata
            val title = meta?.getString(MediaMetadata.METADATA_KEY_TITLE)
                ?: meta?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
            val artist = meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
            val isPlaying = controller.playbackState?.state == PlaybackState.STATE_PLAYING
            val artBitmap = meta?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
                ?: meta?.getBitmap(MediaMetadata.METADATA_KEY_ART)
            val artBytes = artBitmap?.let { encodeCompressedBitmap(it, 96) }

            return mapOf(
                "hasSession" to true,
                "isPlaying" to isPlaying,
                "needsAppWake" to false,
                "title" to title,
                "artist" to artist,
                "packageName" to controller.packageName,
                "appName" to resolveAppName(context, controller.packageName),
                "albumArt" to artBytes
            )
        }

        fun emitSnapshot(context: Context, needsAppWake: Boolean = false) {
            val cb = eventCallback ?: return
            val snapshot = buildSnapshot(context, preferredPackage, needsAppWake)
            mainHandler.post { cb(snapshot) }
        }

        fun resolveAppName(context: Context, packageName: String): String {
            return try {
                val pm = context.packageManager
                val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getApplicationInfo(packageName, PackageManager.ApplicationInfoFlags.of(0L))
                } else {
                    @Suppress("DEPRECATION")
                    pm.getApplicationInfo(packageName, 0)
                }
                pm.getApplicationLabel(appInfo).toString()
            } catch (_: Exception) {
                packageName
            }
        }

        private fun encodeCompressedBitmap(bitmap: Bitmap, maxSize: Int): ByteArray? {
            return try {
                val scaled = if (bitmap.width > maxSize || bitmap.height > maxSize) {
                    val ratio = minOf(maxSize.toFloat() / bitmap.width, maxSize.toFloat() / bitmap.height)
                    val w = maxOf(1, (bitmap.width * ratio).toInt())
                    val h = maxOf(1, (bitmap.height * ratio).toInt())
                    Bitmap.createScaledBitmap(bitmap, w, h, true)
                } else {
                    bitmap
                }
                val out = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.PNG, 85, out)
                out.toByteArray()
            } catch (_: Exception) {
                null
            }
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        attachSessionObserver(applicationContext)
        emitSnapshot(applicationContext)
    }

    override fun onListenerDisconnected() {
        detachSessionObserver()
        super.onListenerDisconnected()
    }
}
