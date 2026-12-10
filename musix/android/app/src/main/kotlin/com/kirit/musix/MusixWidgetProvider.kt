package com.kirit.musix

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.os.Build
import android.widget.RemoteViews
import io.flutter.plugin.common.MethodChannel

abstract class BaseMusixWidgetProvider : AppWidgetProvider() {

    abstract val layoutName: String

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            MusixWidgetProvider.updateWidgetForProvider(
                context,
                appWidgetManager,
                id,
                layoutName
            )
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        MusixWidgetProvider.handleBroadcastAction(context, intent.action)
    }
}

class MusixWidgetProvider : BaseMusixWidgetProvider() {
    override val layoutName: String = "musix_widget_medium"

    companion object {
        const val ACTION_TOGGLE = "com.kirit.musix.WIDGET_TOGGLE"
        const val ACTION_NEXT = "com.kirit.musix.WIDGET_NEXT"
        const val ACTION_PREV = "com.kirit.musix.WIDGET_PREV"
        const val ACTION_FAV = "com.kirit.musix.WIDGET_FAV"
        const val ACTION_DJ = "com.kirit.musix.WIDGET_DJ"
        const val ACTION_SHUFFLE = "com.kirit.musix.WIDGET_SHUFFLE"

        private const val PREFS_NAME = "musix_widget_prefs"
        private const val KEY_TITLE = "widget_title"
        private const val KEY_ARTIST = "widget_artist"
        private const val KEY_PLAYING = "widget_playing"
        private const val KEY_FAV = "widget_fav"
        private const val KEY_DJ = "widget_dj"
        private const val KEY_POS_MS = "widget_pos_ms"
        private const val KEY_DUR_MS = "widget_dur_ms"

        var activeChannel: MethodChannel? = null

        private var cachedTitle: String? = null
        private var cachedArtist: String? = null
        private var cachedIsPlaying: Boolean? = null
        private var cachedIsFav: Boolean? = null
        private var cachedIsDj: Boolean? = null
        private var cachedPosMs: Long? = null
        private var cachedDurMs: Long? = null
        private var cachedBitmap: Bitmap? = null
        private var cachedAppIconBitmap: Bitmap? = null

        private fun resId(context: Context, name: String, defType: String): Int {
            return context.resources.getIdentifier(name, defType, context.packageName)
        }

        fun updateWidgetState(
            context: Context,
            title: String,
            artist: String,
            isPlaying: Boolean,
            isFavorite: Boolean,
            isDjMode: Boolean,
            positionMs: Long,
            durationMs: Long,
            artworkBytes: ByteArray?
        ) {
            cachedTitle = title
            cachedArtist = artist
            cachedIsPlaying = isPlaying
            cachedIsFav = isFavorite
            cachedIsDj = isDjMode
            cachedPosMs = positionMs
            cachedDurMs = durationMs

            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_TITLE, title)
                .putString(KEY_ARTIST, artist)
                .putBoolean(KEY_PLAYING, isPlaying)
                .putBoolean(KEY_FAV, isFavorite)
                .putBoolean(KEY_DJ, isDjMode)
                .putLong(KEY_POS_MS, positionMs)
                .putLong(KEY_DUR_MS, durationMs)
                .apply()

            if (artworkBytes != null && artworkBytes.isNotEmpty()) {
                val raw = BitmapFactory.decodeByteArray(artworkBytes, 0, artworkBytes.size)
                if (raw != null) {
                    cachedBitmap = getRoundedCornerBitmap(raw, 34f, 220)
                }
            } else if (title == "Musix" || title == "Musix Studio") {
                cachedBitmap = null
            }

            pushToAllWidgets(context)
        }

        fun pushToAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)

            val providers = listOf(
                Pair(MusixSmallWidgetProvider::class.java, "musix_widget_small"),
                Pair(MusixWidgetProvider::class.java, "musix_widget_medium"),
                Pair(MusixBigWidgetProvider::class.java, "musix_widget_big")
            )

            for ((cls, layout) in providers) {
                val component = ComponentName(context, cls)
                val ids = manager.getAppWidgetIds(component)
                for (id in ids) {
                    updateWidgetForProvider(context, manager, id, layout)
                }
            }
        }

        fun updateWidgetForProvider(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
            layoutName: String
        ) {
            val layoutId = resId(context, layoutName, "layout")
            if (layoutId == 0) return

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = cachedTitle ?: prefs.getString(KEY_TITLE, "Musix Studio") ?: "Musix Studio"
            val artist = cachedArtist ?: prefs.getString(KEY_ARTIST, "Tap Play to start music") ?: "Tap Play to start music"
            val isPlaying = cachedIsPlaying ?: prefs.getBoolean(KEY_PLAYING, false)
            val isFav = cachedIsFav ?: prefs.getBoolean(KEY_FAV, false)
            val isDj = cachedIsDj ?: prefs.getBoolean(KEY_DJ, false)
            val posMs = cachedPosMs ?: prefs.getLong(KEY_POS_MS, 0L)
            val durMs = cachedDurMs ?: prefs.getLong(KEY_DUR_MS, 0L)

            val views = RemoteViews(context.packageName, layoutId)
            val titleId = resId(context, "widget_title", "id")
            val artistId = resId(context, "widget_artist", "id")
            val appIconId = resId(context, "widget_app_icon", "id")
            val artworkId = resId(context, "widget_artwork", "id")
            val rootId = resId(context, "widget_root", "id")
            val btnPlayId = resId(context, "widget_btn_play", "id")
            val btnPrevId = resId(context, "widget_btn_prev", "id")
            val btnNextId = resId(context, "widget_btn_next", "id")
            val btnFavId = resId(context, "widget_btn_fav", "id")
            val btnDjId = resId(context, "widget_btn_dj", "id")
            val btnShuffleId = resId(context, "widget_btn_shuffle", "id")
            val djBadgeId = resId(context, "widget_dj_badge", "id")
            val progressId = resId(context, "widget_progress", "id")
            val elapsedId = resId(context, "widget_time_elapsed", "id")
            val remainingId = resId(context, "widget_time_remaining", "id")

            val pauseIconId = resId(context, "ic_widget_pause", "drawable")
            val playIconId = resId(context, "ic_widget_play", "drawable")
            val favOnIconId = resId(context, "ic_widget_fav_on", "drawable")
            val favOffIconId = resId(context, "ic_widget_fav_off", "drawable")
            val glassCircleId = resId(context, "musix_widget_glass_circle", "drawable")
            val glassCircleActiveId = resId(context, "musix_widget_glass_circle_active", "drawable")

            if (titleId != 0) views.setTextViewText(titleId, title)
            if (artistId != 0) views.setTextViewText(artistId, artist)
            if (djBadgeId != 0) {
                views.setTextViewText(djBadgeId, if (isDj) "DJ LIVE" else "DJ OFF")
            }

            val safeDur = if (durMs > 0L) durMs else 100L
            val safePos = posMs.coerceIn(0L, safeDur)
            if (progressId != 0) {
                views.setProgressBar(
                    progressId,
                    (safeDur / 1000L).toInt().coerceAtLeast(1),
                    (safePos / 1000L).toInt(),
                    false
                )
            }
            if (elapsedId != 0) {
                views.setTextViewText(elapsedId, formatTime(safePos))
            }
            if (remainingId != 0) {
                val rem = (durMs - safePos).coerceAtLeast(0L)
                views.setTextViewText(remainingId, "-${formatTime(rem)}")
            }

            val appIconBmp = getAppIconBitmap(context)
            if (appIconId != 0 && appIconBmp != null) {
                views.setImageViewBitmap(appIconId, appIconBmp)
            }

            if (artworkId != 0) {
                val displayArt = cachedBitmap ?: appIconBmp
                if (displayArt != null) {
                    views.setImageViewBitmap(artworkId, displayArt)
                }
            }

            if (btnPlayId != 0) {
                val iconRes = if (isPlaying) pauseIconId else playIconId
                if (iconRes != 0) views.setImageViewResource(btnPlayId, iconRes)
            }

            if (btnFavId != 0) {
                val favRes = if (isFav) favOnIconId else favOffIconId
                if (favRes != 0) views.setImageViewResource(btnFavId, favRes)
                val bgRes = if (isFav) glassCircleActiveId else glassCircleId
                if (bgRes != 0) views.setInt(btnFavId, "setBackgroundResource", bgRes)
            }

            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }

            if (rootId != 0) {
                views.setOnClickPendingIntent(
                    rootId,
                    PendingIntent.getActivity(context, 0, openAppIntent, flags)
                )
            }
            if (btnPrevId != 0) {
                views.setOnClickPendingIntent(
                    btnPrevId,
                    buildBroadcastIntent(context, ACTION_PREV, 1, flags)
                )
            }
            if (btnPlayId != 0) {
                views.setOnClickPendingIntent(
                    btnPlayId,
                    buildBroadcastIntent(context, ACTION_TOGGLE, 2, flags)
                )
            }
            if (btnNextId != 0) {
                views.setOnClickPendingIntent(
                    btnNextId,
                    buildBroadcastIntent(context, ACTION_NEXT, 3, flags)
                )
            }
            if (btnFavId != 0) {
                views.setOnClickPendingIntent(
                    btnFavId,
                    buildBroadcastIntent(context, ACTION_FAV, 4, flags)
                )
            }
            if (btnDjId != 0) {
                views.setOnClickPendingIntent(
                    btnDjId,
                    buildBroadcastIntent(context, ACTION_DJ, 5, flags)
                )
            }
            if (btnShuffleId != 0) {
                views.setOnClickPendingIntent(
                    btnShuffleId,
                    buildBroadcastIntent(context, ACTION_SHUFFLE, 6, flags)
                )
            }

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun formatTime(ms: Long): String {
            val totalSec = (ms / 1000L).toInt().coerceAtLeast(0)
            val mins = totalSec / 60
            val secs = totalSec % 60
            return "$mins:${secs.toString().padStart(2, '0')}"
        }

        private fun getAppIconBitmap(context: Context): Bitmap? {
            cachedAppIconBitmap?.let { return it }
            return try {
                val drawable = context.packageManager.getApplicationIcon(context.packageName)
                val size = 128
                val raw = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(raw)
                drawable.setBounds(0, 0, size, size)
                drawable.draw(canvas)
                val rounded = getRoundedCornerBitmap(raw, 28f, size)
                cachedAppIconBitmap = rounded
                rounded
            } catch (_: Exception) {
                null
            }
        }

        private fun buildBroadcastIntent(
            context: Context,
            action: String,
            requestCode: Int,
            flags: Int
        ): PendingIntent {
            val intent = Intent(context, MusixWidgetProvider::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        fun handleBroadcastAction(context: Context, action: String?) {
            if (action == null) return

            val method = when (action) {
                ACTION_TOGGLE -> "widgetToggle"
                ACTION_NEXT -> "widgetNext"
                ACTION_PREV -> "widgetPrev"
                ACTION_FAV -> "widgetFav"
                ACTION_DJ -> "widgetDjToggle"
                ACTION_SHUFFLE -> "widgetShuffle"
                else -> return
            }

            // If Flutter engine is currently alive, invoke directly
            if (activeChannel != null) {
                activeChannel?.invokeMethod(method, null)
                return
            }

            // Otherwise cold-start MainActivity so Android 12+ allows starting foreground playback
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("widget_action", method)
                putExtra("from_widget_cold_start", true)
            }
            context.startActivity(launchIntent)
        }

        private fun getRoundedCornerBitmap(
            bitmap: Bitmap,
            radiusPx: Float,
            targetSize: Int
        ): Bitmap {
            val scaled = Bitmap.createScaledBitmap(bitmap, targetSize, targetSize, true)
            val output = Bitmap.createBitmap(targetSize, targetSize, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(output)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = Rect(0, 0, targetSize, targetSize)
            val rectF = RectF(rect)

            canvas.drawRoundRect(rectF, radiusPx, radiusPx, paint)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            canvas.drawBitmap(scaled, rect, rect, paint)
            return output
        }
    }
}

class MusixSmallWidgetProvider : BaseMusixWidgetProvider() {
    override val layoutName: String = "musix_widget_small"
}

class MusixBigWidgetProvider : BaseMusixWidgetProvider() {
    override val layoutName: String = "musix_widget_big"
}