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
import android.view.KeyEvent
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver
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

        private const val PREFS_NAME = "musix_widget_prefs"
        private const val KEY_TITLE = "widget_title"
        private const val KEY_ARTIST = "widget_artist"
        private const val KEY_PLAYING = "widget_playing"
        private const val KEY_FAV = "widget_fav"
        private const val KEY_DJ = "widget_dj"

        var activeChannel: MethodChannel? = null

        private var cachedTitle: String? = null
        private var cachedArtist: String? = null
        private var cachedIsPlaying: Boolean? = null
        private var cachedIsFav: Boolean? = null
        private var cachedIsDj: Boolean? = null
        private var cachedBitmap: Bitmap? = null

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
            artworkBytes: ByteArray?
        ) {
            cachedTitle = title
            cachedArtist = artist
            cachedIsPlaying = isPlaying
            cachedIsFav = isFavorite
            cachedIsDj = isDjMode

            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_TITLE, title)
                .putString(KEY_ARTIST, artist)
                .putBoolean(KEY_PLAYING, isPlaying)
                .putBoolean(KEY_FAV, isFavorite)
                .putBoolean(KEY_DJ, isDjMode)
                .apply()

            if (artworkBytes != null && artworkBytes.isNotEmpty()) {
                val raw = BitmapFactory.decodeByteArray(artworkBytes, 0, artworkBytes.size)
                if (raw != null) {
                    cachedBitmap = getRoundedCornerBitmap(raw, 28f)
                }
            } else if (title == "Musix" || title == "Musix Player") {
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
            val title = cachedTitle ?: prefs.getString(KEY_TITLE, "Musix Player") ?: "Musix Player"
            val artist = cachedArtist ?: prefs.getString(KEY_ARTIST, "Tap to play your music") ?: "Tap to play your music"
            val isPlaying = cachedIsPlaying ?: prefs.getBoolean(KEY_PLAYING, false)
            val isFav = cachedIsFav ?: prefs.getBoolean(KEY_FAV, false)
            val isDj = cachedIsDj ?: prefs.getBoolean(KEY_DJ, false)

            val views = RemoteViews(context.packageName, layoutId)
            val titleId = resId(context, "widget_title", "id")
            val artistId = resId(context, "widget_artist", "id")
            val btnPlayId = resId(context, "widget_btn_play", "id")
            val artworkId = resId(context, "widget_artwork", "id")
            val rootId = resId(context, "widget_root", "id")
            val btnPrevId = resId(context, "widget_btn_prev", "id")
            val btnNextId = resId(context, "widget_btn_next", "id")
            val btnFavId = resId(context, "widget_btn_fav", "id")
            val btnDjId = resId(context, "widget_btn_dj", "id")
            val djBadgeId = resId(context, "widget_dj_badge", "id")

            val pauseIconId = resId(context, "ic_widget_pause", "drawable")
            val playIconId = resId(context, "ic_widget_play", "drawable")
            val favOnIconId = resId(context, "ic_widget_fav_on", "drawable")
            val favOffIconId = resId(context, "ic_widget_fav_off", "drawable")
            launcherIconId(context)

            if (titleId != 0) views.setTextViewText(titleId, title)
            if (artistId != 0) views.setTextViewText(artistId, artist)
            if (djBadgeId != 0) {
                views.setTextViewText(djBadgeId, if (isDj) "DJ LIVE" else "DJ OFF")
            }

            if (btnPlayId != 0) {
                val iconRes = if (isPlaying) pauseIconId else playIconId
                if (iconRes != 0) views.setImageViewResource(btnPlayId, iconRes)
            }

            if (btnFavId != 0) {
                val favRes = if (isFav) favOnIconId else favOffIconId
                if (favRes != 0) views.setImageViewResource(btnFavId, favRes)
            }

            if (artworkId != 0) {
                val bmp = cachedBitmap
                if (bmp != null) {
                    views.setImageViewBitmap(artworkId, bmp)
                } else {
                    val appIcon = launcherIconId(context)
                    if (appIcon != 0) views.setImageViewResource(artworkId, appIcon)
                }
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

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun launcherIconId(context: Context): Int {
            return resId(context, "ic_launcher", "mipmap")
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
            when (action) {
                ACTION_TOGGLE -> {
                    if (activeChannel != null) {
                        activeChannel?.invokeMethod("widgetToggle", null)
                    } else {
                        dispatchMediaKey(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE)
                    }
                }
                ACTION_NEXT -> {
                    if (activeChannel != null) {
                        activeChannel?.invokeMethod("widgetNext", null)
                    } else {
                        dispatchMediaKey(context, KeyEvent.KEYCODE_MEDIA_NEXT)
                    }
                }
                ACTION_PREV -> {
                    if (activeChannel != null) {
                        activeChannel?.invokeMethod("widgetPrev", null)
                    } else {
                        dispatchMediaKey(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS)
                    }
                }
                ACTION_FAV -> {
                    activeChannel?.invokeMethod("widgetFav", null)
                }
                ACTION_DJ -> {
                    activeChannel?.invokeMethod("widgetDjToggle", null)
                }
            }
        }

        private fun dispatchMediaKey(context: Context, keyCode: Int) {
            val mediaIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                component = ComponentName(context, MediaButtonReceiver::class.java)
                putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
            }
            context.sendBroadcast(mediaIntent)
        }

        private fun getRoundedCornerBitmap(bitmap: Bitmap, radiusPx: Float): Bitmap {
            val size = 180
            val scaled = Bitmap.createScaledBitmap(bitmap, size, size, true)
            val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(output)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = Rect(0, 0, size, size)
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