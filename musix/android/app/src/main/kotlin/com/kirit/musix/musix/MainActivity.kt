package com.kirit.musix

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.RingtoneManager
import android.media.audiofx.Visualizer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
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

class MainActivity : AudioServiceActivity() {
    private val ringtoneChannel = "com.kirit.musix/ringtone"
    private val visualizerMethodChannel = "com.kirit.musix/visualizer"
    private val beatEventChannel = "com.kirit.musix/beat_stream"
    private val widgetChannelName = "com.kirit.musix/widget"

    private var visualizer: Visualizer? = null
    private var beatEventSink: EventChannel.EventSink? = null
    private var runningBassPeak = 24f
    private var runningMidPeak = 18f
    private var prevBassNorm = 0f

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 0. Home Screen Widget MethodChannel
        val widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            widgetChannelName
        )
        MusixWidgetProvider.activeChannel = widgetChannel
        widgetChannel.setMethodCallHandler { call, result ->
            if (call.method == "updateWidget") {
                val title = call.argument<String>("title") ?: "Musix"
                val artist = call.argument<String>("artist") ?: "Tap to play your music"
                val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                val artwork = call.argument<ByteArray>("artwork")
                MusixWidgetProvider.updateWidgetState(
                    this,
                    title,
                    artist,
                    isPlaying,
                    artwork
                )
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        // 1. Real-time FFT Beat Stream EventChannel
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, beatEventChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    beatEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    beatEventSink = null
                }
            })

        // 2. Visualizer Control MethodChannel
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

        // 3. Ringtone Cutter MethodChannel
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