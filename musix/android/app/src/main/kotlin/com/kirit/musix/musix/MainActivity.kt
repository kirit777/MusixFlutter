package com.kirit.musix

import android.Manifest
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.media.audiofx.Visualizer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.os.SystemClock
import android.provider.MediaStore
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.MediaButtonReceiver
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.sqrt

class MainActivity : AudioServiceActivity(), SensorEventListener {
    private val ringtoneChannel = "com.kirit.musix/ringtone"
    private val visualizerMethodChannel = "com.kirit.musix/visualizer"
    private val beatEventChannel = "com.kirit.musix/beat_stream"
    private val widgetChannelName = "com.kirit.musix/widget"

    private var visualizer: Visualizer? = null
    private var beatEventSink: EventChannel.EventSink? = null
    private var runningBassPeak = 24f
    private var runningMidPeak = 18f
    private var prevBassNorm = 0f

    private var sensorManager: SensorManager? = null
    private var accelerometer: Sensor? = null
    private var shakeWakeLock: PowerManager.WakeLock? = null
    private val gravity = FloatArray(3)
    private var firstShakeTimeMs = 0L
    private var lastDoubleShakeTriggerMs = 0L

    private var pendingDeepLink: String? = null
    private var pendingWidgetAction: String? = null
    private var pendingWidgetColdStart: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractExtrasFromIntent(intent)
        initDoubleShakeSensor()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractExtrasFromIntent(intent)
        pendingDeepLink?.let { link ->
            MusixWidgetProvider.activeChannel?.invokeMethod("onDeepLink", link)
            pendingDeepLink = null
        }
        pendingWidgetAction?.let { action ->
            if (MusixWidgetProvider.activeChannel != null) {
                MusixWidgetProvider.activeChannel?.invokeMethod(
                    "onWidgetCommand",
                    mapOf("action" to action, "coldStart" to pendingWidgetColdStart)
                )
                pendingWidgetAction = null
                pendingWidgetColdStart = false
            }
        }
    }

    private fun extractExtrasFromIntent(intent: Intent?) {
        val data = intent?.dataString
        if (data != null && data.startsWith("musix://playlist")) {
            pendingDeepLink = data
        }
        val widgetAction = intent?.getStringExtra("widget_action")
        if (!widgetAction.isNullOrEmpty()) {
            pendingWidgetAction = widgetAction
            pendingWidgetColdStart = intent.getBooleanExtra("from_widget_cold_start", false)
        }
    }

    private fun initDoubleShakeSensor() {
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        shakeWakeLock = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Musix::DoubleShakeDetector"
        )
        accelerometer?.let { sensor ->
            sensorManager?.registerListener(
                this,
                sensor,
                SensorManager.SENSOR_DELAY_GAME
            )
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || event.sensor.type != Sensor.TYPE_ACCELEROMETER) return

        val alpha = 0.8f
        gravity[0] = alpha * gravity[0] + (1f - alpha) * event.values[0]
        gravity[1] = alpha * gravity[1] + (1f - alpha) * event.values[1]
        gravity[2] = alpha * gravity[2] + (1f - alpha) * event.values[2]

        val lx = event.values[0] - gravity[0]
        val ly = event.values[1] - gravity[1]
        val lz = event.values[2] - gravity[2]
        val linearAccel = sqrt(lx * lx + ly * ly + lz * lz)

        if (linearAccel > 14.8f) {
            val now = SystemClock.elapsedRealtime()
            if (firstShakeTimeMs == 0L || (now - firstShakeTimeMs) > 1250L) {
                firstShakeTimeMs = now
            } else if ((now - firstShakeTimeMs) in 200L..1250L &&
                (now - lastDoubleShakeTriggerMs) > 1600L
            ) {
                firstShakeTimeMs = 0L
                lastDoubleShakeTriggerMs = now
                triggerDoubleShakeNextTrack()
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun triggerDoubleShakeNextTrack() {
        runOnUiThread {
            if (MusixWidgetProvider.activeChannel != null) {
                MusixWidgetProvider.activeChannel?.invokeMethod("widgetNext", null)
            } else {
                val mediaIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                    component = ComponentName(
                        this@MainActivity,
                        MediaButtonReceiver::class.java
                    )
                    putExtra(
                        Intent.EXTRA_KEY_EVENT,
                        KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_NEXT)
                    )
                }
                sendBroadcast(mediaIntent)
            }
        }
    }

    private fun updatePlaybackWakeAndScreenFlags(keepOn: Boolean) {
        runOnUiThread {
            if (keepOn) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                if (shakeWakeLock?.isHeld == false) {
                    shakeWakeLock?.acquire(4 * 60 * 60 * 1000L)
                }
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                if (shakeWakeLock?.isHeld == true) {
                    shakeWakeLock?.release()
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            widgetChannelName
        )
        MusixWidgetProvider.activeChannel = widgetChannel
        widgetChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    val title = call.argument<String>("title") ?: "Musix Studio"
                    val artist = call.argument<String>("artist") ?: "Tap Play to start music"
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val isFavorite = call.argument<Boolean>("isFavorite") ?: false
                    val isDjMode = call.argument<Boolean>("isDjMode") ?: false
                    val positionMs = (call.argument<Number>("positionMs") ?: 0L).toLong()
                    val durationMs = (call.argument<Number>("durationMs") ?: 0L).toLong()
                    val artwork = call.argument<ByteArray>("artwork")
                    MusixWidgetProvider.updateWidgetState(
                        this,
                        title,
                        artist,
                        isPlaying,
                        isFavorite,
                        isDjMode,
                        positionMs,
                        durationMs,
                        artwork
                    )
                    result.success(true)
                }

                "getPendingWidgetAction" -> {
                    val act = pendingWidgetAction
                    val cold = pendingWidgetColdStart
                    pendingWidgetAction = null
                    pendingWidgetColdStart = false
                    if (act != null) {
                        result.success(mapOf("action" to act, "coldStart" to cold))
                    } else {
                        result.success(null)
                    }
                }

                "minimizeToBackground" -> {
                    moveTaskToBack(true)
                    result.success(true)
                }

                "setKeepScreenOn" -> {
                    val keepOn = call.argument<Boolean>("keepOn") ?: false
                    updatePlaybackWakeAndScreenFlags(keepOn)
                    result.success(true)
                }

                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val subject = call.argument<String>("subject") ?: "Musix Playlist"
                    val sendIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_SUBJECT, subject)
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    val chooser = Intent.createChooser(sendIntent, "Share Playlist").apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(chooser)
                    result.success(true)
                }

                "shareImage" -> {
                    val tempPath = call.argument<String>("tempPath") ?: ""
                    val subject = call.argument<String>("subject") ?: "Musix Playlist QR"
                    val text = call.argument<String>("text") ?: ""
                    val srcFile = File(tempPath)
                    if (srcFile.exists()) {
                        val contentUri = saveQrPngToMediaStore(srcFile)
                        srcFile.delete()
                        if (contentUri != null) {
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, contentUri)
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                putExtra(Intent.EXTRA_TEXT, text)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            val chooser = Intent.createChooser(sendIntent, "Share Playlist QR").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(chooser)
                        }
                    }
                    result.success(true)
                }

                "getInitialDeepLink" -> {
                    val link = pendingDeepLink
                    pendingDeepLink = null
                    result.success(link)
                }

                "saveDownloadedAudio" -> {
                    val tempPath = call.argument<String>("tempPath") ?: ""
                    val title = call.argument<String>("title") ?: "Musix_Song"
                    val artist = call.argument<String>("artist") ?: "Unknown Artist"
                    val album = call.argument<String>("album") ?: "Musix Downloads"

                    Thread {
                        try {
                            val saved = saveAudioFileToMusicLibrary(
                                File(tempPath),
                                title,
                                artist,
                                album
                            )
                            runOnUiThread {
                                result.success(saved)
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("DOWNLOAD_SAVE_ERROR", e.message, null)
                            }
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, beatEventChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    beatEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    beatEventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, visualizerMethodChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "attachSession" -> {
                        val sessionId = call.argument<Int>("sessionId") ?: 0
                        val attached = attachVisualizerToSession(sessionId)
                        result.success(attached)
                    }
                    "release" -> {
                        releaseVisualizer()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ringtoneChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canWriteSettings" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.System.canWrite(this)
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "openWriteSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_WRITE_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "trimAndSaveRingtone" -> {
                        val sourcePath = call.argument<String>("sourcePath") ?: ""
                        val title = call.argument<String>("title") ?: "Musix_Ringtone"
                        val startMs = (call.argument<Number>("startMs") ?: 0).toLong()
                        val endMs = (call.argument<Number>("endMs") ?: 15000).toLong()
                        val ringtoneType = call.argument<Int>("ringtoneType") ?: 0

                        Thread {
                            try {
                                val tempWav = File(cacheDir, "trimmed_${System.currentTimeMillis()}.wav")
                                trimAudioToWav(sourcePath, tempWav, startMs * 1000L, endMs * 1000L)

                                val savedUri = insertIntoMediaStore(tempWav, title, ringtoneType)
                                tempWav.delete()

                                if (savedUri != null && ringtoneType > 0) {
                                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.System.canWrite(this)) {
                                        RingtoneManager.setActualDefaultRingtoneUri(
                                            this,
                                            ringtoneType,
                                            savedUri
                                        )
                                    }
                                }

                                runOnUiThread {
                                    result.success(savedUri?.toString())
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("TRIM_ERROR", e.message, null)
                                }
                            }
                        }.start()
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun saveAudioFileToMusicLibrary(
        tempFile: File,
        title: String,
        artist: String,
        album: String
    ): String? {
        if (!tempFile.exists() || tempFile.length() == 0L) return null

        val safeTitle = title
            .replace(Regex("[^a-zA-Z0-9_\\- ]"), "")
            .trim()
            .ifEmpty { "Musix_Track" }
        val fileName = "${safeTitle}_${System.currentTimeMillis() % 10000}.m4a"

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.TITLE, title.trim().ifEmpty { safeTitle })
            put(MediaStore.MediaColumns.MIME_TYPE, "audio/mp4")
            put(MediaStore.Audio.Media.ARTIST, artist)
            put(MediaStore.Audio.Media.ALBUM, album)
            put(MediaStore.Audio.Media.IS_MUSIC, true)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_MUSIC}/Musix"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            } else {
                val musicDir = File(
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                    "Musix"
                )
                musicDir.mkdirs()
                val dest = File(musicDir, fileName)
                tempFile.copyTo(dest, overwrite = true)
                put(MediaStore.MediaColumns.DATA, dest.absolutePath)
            }
        }

        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }

        val uri = contentResolver.insert(collection, values) ?: return null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            contentResolver.openOutputStream(uri)?.use { out ->
                tempFile.inputStream().use { input ->
                    input.copyTo(out)
                }
            }
            val update = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            contentResolver.update(uri, update, null, null)
        } else {
            val musicDir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                "Musix"
            )
            val dest = File(musicDir, fileName)
            MediaScannerConnection.scanFile(
                this,
                arrayOf(dest.absolutePath),
                arrayOf("audio/mp4"),
                null
            )
        }

        tempFile.delete()
        return uri.toString()
    }

private fun saveQrPngToMediaStore(tempFile: File): Uri? {
        val fileName = "Musix_QR_${System.currentTimeMillis() % 100000}.png"
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.MIME_TYPE, "image/png")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_PICTURES}/Musix"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = contentResolver.insert(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            values
        ) ?: return null

        contentResolver.openOutputStream(uri)?.use { out ->
            tempFile.inputStream().use { input ->
                input.copyTo(out)
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val update = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            contentResolver.update(uri, update, null, null)
        }
        return uri
    }
    
    private fun attachVisualizerToSession(sessionId: Int): Boolean {
        if (sessionId <= 0) return false
        val hasPerm = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasPerm) return false

        releaseVisualizer()

        return try {
            val viz = Visualizer(sessionId)
            val range = Visualizer.getCaptureSizeRange()
            val targetSize = 256.coerceIn(range[0], range[1])
            viz.captureSize = targetSize

            val rate = (Visualizer.getMaxCaptureRate() / 2).coerceAtLeast(10000)
            viz.setDataCaptureListener(
                object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(
                        visualizer: Visualizer?,
                        waveform: ByteArray?,
                        samplingRate: Int
                    ) {
                    }

                    override fun onFftDataCapture(
                        visualizer: Visualizer?,
                        fft: ByteArray?,
                        samplingRate: Int
                    ) {
                        if (fft == null || fft.size < 32) return

                        var bassSum = 0f
                        for (k in 1..3) {
                            val idx = k * 2
                            if (idx + 1 < fft.size) {
                                bassSum += hypot(fft[idx].toFloat(), fft[idx + 1].toFloat())
                            }
                        }
                        val bassAvg = bassSum / 3f

                        var midSum = 0f
                        for (k in 4..14) {
                            val idx = k * 2
                            if (idx + 1 < fft.size) {
                                midSum += hypot(fft[idx].toFloat(), fft[idx + 1].toFloat())
                            }
                        }
                        val midAvg = midSum / 11f

                        runningBassPeak = max(bassAvg, max(16f, runningBassPeak * 0.965f))
                        runningMidPeak = max(midAvg, max(12f, runningMidPeak * 0.965f))

                        val bassNorm = (bassAvg / runningBassPeak).coerceIn(0f, 1f)
                        val midNorm = (midAvg / runningMidPeak).coerceIn(0f, 1f)
                        val isKick = bassNorm > 0.62f && (bassNorm - prevBassNorm) > 0.13f
                        prevBassNorm = bassNorm

                        val payload = mapOf(
                            "bass" to bassNorm.toDouble(),
                            "mid" to midNorm.toDouble(),
                            "isKick" to isKick
                        )
                        runOnUiThread {
                            beatEventSink?.success(payload)
                        }
                    }
                },
                rate,
                false,
                true
            )
            viz.enabled = true
            visualizer = viz
            true
        } catch (_: Exception) {
            releaseVisualizer()
            false
        }
    }

    private fun releaseVisualizer() {
        try {
            visualizer?.enabled = false
            visualizer?.release()
        } catch (_: Exception) {
        }
        visualizer = null
    }

    override fun onDestroy() {
        sensorManager?.unregisterListener(this)
        if (shakeWakeLock?.isHeld == true) {
            shakeWakeLock?.release()
        }
        MusixWidgetProvider.activeChannel = null
        releaseVisualizer()
        super.onDestroy()
    }

    private fun trimAudioToWav(
        sourcePath: String,
        outFile: File,
        startUs: Long,
        endUs: Long
    ) {
        val extractor = MediaExtractor()
        extractor.setDataSource(sourcePath)

        var audioTrackIndex = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val trackFormat = extractor.getTrackFormat(i)
            val mime = trackFormat.getString(MediaFormat.KEY_MIME) ?: ""
            if (mime.startsWith("audio/")) {
                audioTrackIndex = i
                format = trackFormat
                break
            }
        }

        if (audioTrackIndex < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("No audio track found in file")
        }

        extractor.selectTrack(audioTrackIndex)
        val mime = format.getString(MediaFormat.KEY_MIME)!!
        val sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
            format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        } else 44100
        val channelCount = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
            format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        } else 2

        val codec = MediaCodec.createDecoderByType(mime)
        codec.configure(format, null, null, 0)
        codec.start()

        extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

        val pcmOut = ByteArrayOutputStream()
        val bufferInfo = MediaCodec.BufferInfo()
        var sawInputEOS = false
        var sawOutputEOS = false

        while (!sawOutputEOS) {
            if (!sawInputEOS) {
                val inputIndex = codec.dequeueInputBuffer(10_000)
                if (inputIndex >= 0) {
                    val inputBuffer = codec.getInputBuffer(inputIndex)!!
                    val sampleSize = extractor.readSampleData(inputBuffer, 0)
                    val sampleTime = extractor.sampleTime

                    if (sampleSize < 0 || sampleTime > endUs) {
                        codec.queueInputBuffer(
                            inputIndex,
                            0,
                            0,
                            0L,
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM
                        )
                        sawInputEOS = true
                    } else {
                        codec.queueInputBuffer(inputIndex, 0, sampleSize, sampleTime, 0)
                        extractor.advance()
                    }
                }
            }

            val outputIndex = codec.dequeueOutputBuffer(bufferInfo, 10_000)
            if (outputIndex >= 0) {
                val outBuffer = codec.getOutputBuffer(outputIndex)!!
                if (bufferInfo.size > 0 && bufferInfo.presentationTimeUs >= startUs && bufferInfo.presentationTimeUs <= endUs) {
                    val chunk = ByteArray(bufferInfo.size)
                    outBuffer.position(bufferInfo.offset)
                    outBuffer.get(chunk)
                    pcmOut.write(chunk)
                }
                codec.releaseOutputBuffer(outputIndex, false)
                if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    sawOutputEOS = true
                }
            }
        }

        codec.stop()
        codec.release()
        extractor.release()

        writeWavFile(outFile, pcmOut.toByteArray(), sampleRate, channelCount)
    }

    private fun writeWavFile(
        outFile: File,
        pcmData: ByteArray,
        sampleRate: Int,
        channels: Int
    ) {
        val bitsPerSample = 16
        val byteRate = sampleRate * channels * bitsPerSample / 8
        val blockAlign = channels * bitsPerSample / 8
        val totalDataLen = pcmData.size + 36

        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(totalDataLen)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16)
        header.putShort(1.toShort())
        header.putShort(channels.toShort())
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(blockAlign.toShort())
        header.putShort(bitsPerSample.toShort())
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(pcmData.size)

        FileOutputStream(outFile).use { fos ->
            fos.write(header.array())
            fos.write(pcmData)
        }
    }

    private fun insertIntoMediaStore(wavFile: File, title: String, ringtoneType: Int): Uri? {
        val safeName = title.replace(Regex("[^a-zA-Z0-9_\\- ]"), "").trim().ifEmpty { "Musix_Ringtone" }
        val fileName = "${safeName}_${System.currentTimeMillis() % 10000}.wav"

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.TITLE, safeName)
            put(MediaStore.MediaColumns.MIME_TYPE, "audio/wav")
            put(MediaStore.Audio.Media.IS_RINGTONE, true)
            put(MediaStore.Audio.Media.IS_NOTIFICATION, ringtoneType == RingtoneManager.TYPE_NOTIFICATION)
            put(MediaStore.Audio.Media.IS_ALARM, ringtoneType == RingtoneManager.TYPE_ALARM)
            put(MediaStore.Audio.Media.IS_MUSIC, true)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val subDir = when (ringtoneType) {
                    RingtoneManager.TYPE_NOTIFICATION -> Environment.DIRECTORY_NOTIFICATIONS
                    RingtoneManager.TYPE_ALARM -> Environment.DIRECTORY_ALARMS
                    else -> Environment.DIRECTORY_RINGTONES
                }
                put(MediaStore.MediaColumns.RELATIVE_PATH, subDir)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            } else {
                val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_RINGTONES)
                dir.mkdirs()
                val dest = File(dir, fileName)
                wavFile.copyTo(dest, overwrite = true)
                put(MediaStore.MediaColumns.DATA, dest.absolutePath)
            }
        }

        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }

        val uri = contentResolver.insert(collection, values) ?: return null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            contentResolver.openOutputStream(uri)?.use { out ->
                wavFile.inputStream().use { input ->
                    input.copyTo(out)
                }
            }
            val update = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            contentResolver.update(uri, update, null, null)
        }

        return uri
    }
}