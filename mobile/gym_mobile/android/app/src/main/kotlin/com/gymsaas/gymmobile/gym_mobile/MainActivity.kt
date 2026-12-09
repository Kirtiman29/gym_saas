package com.gymsaas.gymmobile.gym_mobile

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.browse.MediaBrowser
import android.media.session.MediaController
import android.media.session.PlaybackState
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.gymsaas.gymmobile/music"
        private const val EVENT_CHANNEL = "com.gymsaas.gymmobile/music_events"

        private val KNOWN_MUSIC_PACKAGES = listOf(
            "com.spotify.music",
            "com.google.android.apps.youtube.music",
            "com.jio.media.jiobeats",
            "com.bsbportal.music",
            "com.gaana",
            "com.apple.android.music",
            "com.amazon.mp3",
            "com.sec.android.app.music",
            "com.miui.player",
            "com.heytap.music",
            "com.oppo.music",
            "com.coloros.music",
            "com.android.bbkmusic",
            "com.vivo.music",
            "com.transsion.music",
            "com.android.music",
            "com.google.android.music",
            "com.dywx.larkplayer",
            "com.maxmpz.audioplayer",
            "org.videolan.vlc",
            "com.rhmsoft.pulsar",
            "com.piyush.music",
            "code.name.monkey.retromusic",
            "com.aimp.player",
            "com.sonyericsson.music",
            "com.soundcloud.android",
            "in.krosbits.musicolet"
        )

        private val EXCLUDED_SYSTEM_PACKAGES = setOf(
            "com.android.soundpicker",
            "com.android.providers.media",
            "com.android.providers.media.module",
            "com.google.android.providers.media.module",
            "com.android.documentsui",
            "com.google.android.documentsui",
            "com.google.android.apps.docs",
            "com.android.bluetooth"
        )
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaBrowser: MediaBrowser? = null
    private var browserPackage: String? = null
    private var browserController: MediaController? = null
    private var browserCallback: MediaController.Callback? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        LocalMusicPlayer.setStateListener {
            RunMusicNotificationListener.emitSnapshot(applicationContext)
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    RunMusicNotificationListener.setEventCallback(applicationContext) { snapshot ->
                        events.success(snapshot)
                    }
                    events.success(getCurrentStateMap(RunMusicNotificationListener.preferredPackage))
                }

                override fun onCancel(arguments: Any?) {
                    RunMusicNotificationListener.setEventCallback(applicationContext, null)
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                val preferredPkg = call.argument<String>("preferredPackage")
                if (call.hasArgument("preferredPackage")) {
                    RunMusicNotificationListener.preferredPackage = preferredPkg
                }

                when (call.method) {
                    "getInstalledMusicApps" -> {
                        result.success(queryInstalledMusicApps())
                    }
                    "getLocalSongs" -> {
                        result.success(LocalMusicPlayer.getSongsAsMaps(applicationContext))
                    }
                    "playLocalSong" -> {
                        val songId = call.argument<String>("songId")
                        if (songId.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            disconnectMediaBrowser()
                            RunMusicNotificationListener.preferredPackage = LocalMusicPlayer.LOCAL_PACKAGE
                            result.success(LocalMusicPlayer.playSongById(applicationContext, songId))
                        }
                    }
                    "getQueueItems" -> {
                        result.success(
                            RunMusicNotificationListener.getQueueItems(applicationContext, preferredPkg)
                        )
                    }
                    "skipToQueueItem" -> {
                        val queueId = call.argument<String>("queueId") ?: ""
                        result.success(
                            RunMusicNotificationListener.skipToQueueItem(
                                applicationContext,
                                queueId,
                                preferredPkg
                            )
                        )
                    }
                    "isNotificationAccessGranted" -> {
                        result.success(
                            RunMusicNotificationListener.isNotificationAccessGranted(applicationContext)
                        )
                    }
                    "openNotificationAccessSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    "openMusicApp" -> {
                        val pkg = call.argument<String>("packageName")
                        result.success(launchMusicApp(pkg))
                    }
                    "setPreferredPackage" -> {
                        val pkg = call.argument<String>("packageName")
                        RunMusicNotificationListener.preferredPackage = pkg
                        if (pkg != LocalMusicPlayer.LOCAL_PACKAGE) {
                            LocalMusicPlayer.stopAndClear(applicationContext)
                            connectMediaBrowserIfSupported(pkg)
                        } else {
                            disconnectMediaBrowser()
                        }
                        RunMusicNotificationListener.emitSnapshot(applicationContext)
                        result.success(true)
                    }
                    "getCurrentState" -> {
                        if (!preferredPkg.isNullOrBlank() &&
                            preferredPkg != LocalMusicPlayer.LOCAL_PACKAGE &&
                            browserPackage != preferredPkg
                        ) {
                            connectMediaBrowserIfSupported(preferredPkg)
                        }
                        result.success(getCurrentStateMap(preferredPkg))
                    }
                    "play" -> {
                        result.success(handlePlaybackCommand("play", preferredPkg))
                    }
                    "pause" -> {
                        result.success(handlePlaybackCommand("pause", preferredPkg))
                    }
                    "playPause" -> {
                        result.success(handlePlaybackCommand("playPause", preferredPkg))
                    }
                    "next" -> {
                        result.success(handlePlaybackCommand("next", preferredPkg))
                    }
                    "previous" -> {
                        result.success(handlePlaybackCommand("previous", preferredPkg))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        disconnectMediaBrowser()
        LocalMusicPlayer.setStateListener(null)
        LocalMusicPlayer.release(applicationContext)
        super.onDestroy()
    }

    private fun connectMediaBrowserIfSupported(packageName: String?) {
        if (packageName.isNullOrBlank() || packageName == LocalMusicPlayer.LOCAL_PACKAGE) {
            disconnectMediaBrowser()
            return
        }
        if (browserPackage == packageName && mediaBrowser?.isConnected == true) {
            return
        }
        disconnectMediaBrowser()

        val browserIntent = Intent("android.media.browse.MediaBrowserService").setPackage(packageName)
        val services = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentServices(browserIntent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentServices(browserIntent, 0)
        }
        val serviceInfo = services.firstOrNull()?.serviceInfo ?: return
        val component = ComponentName(serviceInfo.packageName, serviceInfo.name)
        browserPackage = packageName

        try {
            var browserRef: MediaBrowser? = null
            val connectionCallback = object : MediaBrowser.ConnectionCallback() {
                override fun onConnected() {
                    val token = browserRef?.sessionToken ?: return
                    val controller = MediaController(applicationContext, token)
                    val cb = object : MediaController.Callback() {
                        override fun onPlaybackStateChanged(state: PlaybackState?) {
                            RunMusicNotificationListener.emitSnapshot(applicationContext)
                        }

                        override fun onMetadataChanged(metadata: MediaMetadata?) {
                            RunMusicNotificationListener.emitSnapshot(applicationContext)
                        }
                    }
                    browserController = controller
                    browserCallback = cb
                    controller.registerCallback(cb, mainHandler)
                    RunMusicNotificationListener.emitSnapshot(applicationContext)
                }

                override fun onConnectionFailed() {
                    browserController = null
                }

                override fun onConnectionSuspended() {
                    browserController = null
                }
            }
            val browser = MediaBrowser(applicationContext, component, connectionCallback, Bundle.EMPTY)
            browserRef = browser
            mediaBrowser = browser
            browser.connect()
        } catch (_: Exception) {
            disconnectMediaBrowser()
        }
    }

    private fun disconnectMediaBrowser() {
        try {
            val cb = browserCallback
            if (cb != null) {
                browserController?.unregisterCallback(cb)
            }
            mediaBrowser?.disconnect()
        } catch (_: Exception) {
        }
        browserCallback = null
        browserController = null
        mediaBrowser = null
        browserPackage = null
    }

    private fun getActiveExternalController(preferredPkg: String?): MediaController? {
        val listenerCtrl = RunMusicNotificationListener.getBestActiveController(applicationContext, preferredPkg)
        if (listenerCtrl != null) return listenerCtrl
        if (!preferredPkg.isNullOrBlank() && preferredPkg == browserPackage) {
            return browserController
        }
        return null
    }

    private fun getCurrentStateMap(preferredPkg: String?): Map<String, Any?> {
        if (preferredPkg == LocalMusicPlayer.LOCAL_PACKAGE ||
            (preferredPkg.isNullOrBlank() && LocalMusicPlayer.isPlaying())
        ) {
            val local = LocalMusicPlayer.currentSnapshot()
            if (local != null) return local
            if (preferredPkg == LocalMusicPlayer.LOCAL_PACKAGE) {
                return mapOf(
                    "hasSession" to false,
                    "isPlaying" to false,
                    "needsAppWake" to false,
                    "title" to null,
                    "artist" to null,
                    "packageName" to LocalMusicPlayer.LOCAL_PACKAGE,
                    "appName" to LocalMusicPlayer.LOCAL_APP_NAME,
                    "albumArt" to null
                )
            }
        }

        if (RunMusicNotificationListener.isNotificationAccessGranted(applicationContext)) {
            RunMusicNotificationListener.attachSessionObserver(applicationContext)
            val snap = RunMusicNotificationListener.buildSnapshot(applicationContext, preferredPkg)
            if (snap["hasSession"] == true) return snap
        }

        val browserCtrl = if (!preferredPkg.isNullOrBlank() && preferredPkg == browserPackage) {
            browserController
        } else {
            null
        }
        if (browserCtrl != null) {
            val meta = browserCtrl.metadata
            val title = meta?.getString(MediaMetadata.METADATA_KEY_TITLE)
                ?: meta?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
            val artist = meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
            val isPlaying = browserCtrl.playbackState?.state == PlaybackState.STATE_PLAYING
            return mapOf(
                "hasSession" to true,
                "isPlaying" to isPlaying,
                "needsAppWake" to false,
                "title" to title,
                "artist" to artist,
                "packageName" to browserPackage,
                "appName" to browserPackage?.let { RunMusicNotificationListener.resolveAppName(applicationContext, it) },
                "albumArt" to null
            )
        }

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val isActive = audioManager?.isMusicActive ?: false
        return mapOf(
            "hasSession" to false,
            "isPlaying" to isActive,
            "needsAppWake" to false,
            "title" to null,
            "artist" to null,
            "packageName" to preferredPkg,
            "appName" to preferredPkg?.let { RunMusicNotificationListener.resolveAppName(applicationContext, it) },
            "albumArt" to null
        )
    }

    private fun handlePlaybackCommand(command: String, preferredPkg: String?): Boolean {
        // 1. Built-in local phone library player
        if (preferredPkg == LocalMusicPlayer.LOCAL_PACKAGE ||
            (LocalMusicPlayer.isActive() && preferredPkg.isNullOrBlank())
        ) {
            return when (command) {
                "play" -> LocalMusicPlayer.play(applicationContext)
                "pause" -> LocalMusicPlayer.pause()
                "playPause" -> LocalMusicPlayer.playPause(applicationContext)
                "next" -> LocalMusicPlayer.next(applicationContext)
                "previous" -> LocalMusicPlayer.previous(applicationContext)
                else -> false
            }
        }

        // 2. External app via active MediaController (NotificationListener OR MediaBrowser)
        val controller = getActiveExternalController(preferredPkg)
        if (controller != null) {
            val controls = controller.transportControls
            when (command) {
                "play" -> controls.play()
                "pause" -> controls.pause()
                "playPause" -> {
                    val isPlaying = controller.playbackState?.state == PlaybackState.STATE_PLAYING
                    if (isPlaying) controls.pause() else controls.play()
                }
                "next" -> controls.skipToNext()
                "previous" -> controls.skipToPrevious()
            }
            mainHandler.postDelayed({
                RunMusicNotificationListener.emitSnapshot(applicationContext, needsAppWake = false)
            }, 250)
            return true
        }

        // 3. Targeted ACTION_MEDIA_BUTTON broadcast directly to preferredPkg's MediaButtonReceiver
        val keyCode = when (command) {
            "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
            "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
            "playPause" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return false
        }

        val sentTargeted = if (!preferredPkg.isNullOrBlank()) {
            dispatchTargetedMediaButton(preferredPkg, keyCode)
        } else {
            false
        }
        if (!sentTargeted) {
            dispatchMediaKey(keyCode)
        }

        // Verify after 550ms whether the external player actually started in background
        if (command == "play" || command == "playPause") {
            mainHandler.postDelayed({
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                val nowActive = audioManager?.isMusicActive == true ||
                    getActiveExternalController(preferredPkg)?.playbackState?.state == PlaybackState.STATE_PLAYING
                RunMusicNotificationListener.emitSnapshot(
                    applicationContext,
                    needsAppWake = !nowActive && !preferredPkg.isNullOrBlank()
                )
            }, 550)
        }
        return true
    }

    private fun dispatchTargetedMediaButton(packageName: String, keyCode: Int): Boolean {
        return try {
            val queryIntent = Intent(Intent.ACTION_MEDIA_BUTTON).setPackage(packageName)
            val receivers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryBroadcastReceivers(queryIntent, PackageManager.ResolveInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                packageManager.queryBroadcastReceivers(queryIntent, 0)
            }
            val receiverInfo = receivers.firstOrNull()?.activityInfo ?: return false
            val component = ComponentName(receiverInfo.packageName, receiverInfo.name)
            val now = SystemClock.uptimeMillis()

            val downIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                this.component = component
                putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
            }
            val upIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                this.component = component
                putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
            }
            applicationContext.sendBroadcast(downIntent)
            applicationContext.sendBroadcast(upIntent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun dispatchMediaKey(keyCode: Int) {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        val now = SystemClock.uptimeMillis()
        audioManager.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
        audioManager.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
    }

    private fun launchMusicApp(packageName: String?): Boolean {
        if (packageName.isNullOrBlank() || packageName == LocalMusicPlayer.LOCAL_PACKAGE) return false
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName) ?: return false
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(launchIntent)
        return true
    }

    private fun queryInstalledMusicApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val discovered = linkedMapOf<String, String>()

        fun addIfLaunchablePlayer(pkg: String?) {
            if (pkg.isNullOrBlank()) return
            if (pkg == applicationContext.packageName) return
            if (EXCLUDED_SYSTEM_PACKAGES.contains(pkg)) return
            if (discovered.containsKey(pkg)) return
            val launch = pm.getLaunchIntentForPackage(pkg) ?: return
            if (launch.resolveActivity(pm) == null) return
            discovered[pkg] = RunMusicNotificationListener.resolveAppName(applicationContext, pkg)
        }

        // 1. Standard CATEGORY_APP_MUSIC launchers
        val musicIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_APP_MUSIC)
        }
        val musicActivities = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(musicIntent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(musicIntent, 0)
        }
        for (info in musicActivities) {
            addIfLaunchablePlayer(info.activityInfo?.packageName)
        }

        // 2. Local audio players handling ACTION_VIEW audio/*
        val audioViewIntent = Intent(Intent.ACTION_VIEW).apply {
            type = "audio/*"
        }
        val audioHandlers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(audioViewIntent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(audioViewIntent, 0)
        }
        for (info in audioHandlers) {
            addIfLaunchablePlayer(info.activityInfo?.packageName)
        }

        // 3. Modern MediaBrowserService players (local & streaming)
        val browserIntent = Intent("android.media.browse.MediaBrowserService")
        val browserServices = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentServices(browserIntent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentServices(browserIntent, 0)
        }
        for (info in browserServices) {
            addIfLaunchablePlayer(info.serviceInfo?.packageName)
        }

        // 4. Probe known streaming + OEM local player packages
        for (pkg in KNOWN_MUSIC_PACKAGES) {
            addIfLaunchablePlayer(pkg)
        }

        return discovered.entries
            .sortedBy { it.value.lowercase() }
            .map { (pkg, name) ->
                val iconBytes = try {
                    val drawable = pm.getApplicationIcon(pkg)
                    drawableToPngBytes(drawable, 72)
                } catch (_: Exception) {
                    null
                }
                mapOf(
                    "packageName" to pkg,
                    "appName" to name,
                    "icon" to iconBytes
                )
            }
    }

    private fun drawableToPngBytes(drawable: Drawable, sizePx: Int): ByteArray? {
        return try {
            val bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 90, out)
            out.toByteArray()
        } catch (_: Exception) {
            null
        }
    }
}
