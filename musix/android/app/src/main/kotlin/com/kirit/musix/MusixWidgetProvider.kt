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
import android.widget.ImageView
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver
import io.flutter.plugin.common.MethodChannel

class MusixWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_TOGGLE = "com.kirit.musix.WIDGET_TOGGLE"
        const val ACTION_NEXT = "com.kirit.musix.WIDGET_NEXT"
        const val ACTION_PREV = "com.kirit.musix.WIDGET_PREV"

        var activeChannel: MethodChannel? = null

        private var cachedTitle: String = "Musix Player"
        private var cachedArtist: String = "Tap to play your music"
        private var cachedIsPlaying: Boolean = false
        private var cachedBitmap: Bitmap? = null

        private fun resId(context: Context, name: String, defType: String): Int {
            return context.resources.getIdentifier(name, defType, context.packageName)
        }

        fun updateWidgetState(
            context: Context,
            title: String,
            artist: String,
            isPlaying: Boolean,
            artworkBytes: ByteArray?
        ) {
            cachedTitle = title
            cachedArtist = artist
            cachedIsPlaying = isPlaying

            if (artworkBytes != null && artworkBytes.isNotEmpty()) {
                val raw = BitmapFactory.decodeByteArray(artworkBytes, 0, artworkBytes.size)
                if (raw != null) {
                    cachedBitmap = getRoundedCornerBitmap(raw, 28f)
                }
            } else if (title == "Musix") {
                cachedBitmap = null
            }

            pushToAllWidgets(context)
        }

        fun pushToAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, MusixWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateSingleWidget(context, manager, id)
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val layoutId = resId(context, "musix_widget", "layout")
            if (layoutId == 0) return

            val views = RemoteViews(context.packageName, layoutId)
            val titleId = resId(context, "widget_title", "id")
            val artistId = resId(context, "widget_artist", "id")
            val btnPlayId = resId(context, "widget_btn_play", "id")
            val artworkId = resId(context, "widget_artwork", "id")
            val rootId = resId(context, "widget_root", "id")
            val btnPrevId = resId(context, "widget_btn_prev", "id")
            val btnNextId = resId(context, "widget_btn_next", "id")

            val pauseIconId = resId(context, "ic_widget_pause", "drawable")
            val playIconId = resId(context, "ic_widget_play", "drawable")
            val noteIconId = resId(context, "ic_widget_note", "drawable")

            views.setTextViewText(titleId, cachedTitle)
            views.setTextViewText(artistId, cachedArtist)

            views.setImageViewResource(
                btnPlayId,
                if (cachedIsPlaying) pauseIconId else playIconId
            )

            val bmp = cachedBitmap
            if (bmp != null) {
                views.setImageViewBitmap(artworkId, bmp)
                views.setInt(
                    artworkId,
                    "setScaleType",
                    ImageView.ScaleType.CENTER_CROP.ordinal
                )
            } else {
                views.setImageViewResource(artworkId, noteIconId)
                views.setInt(
                    artworkId,
                    "setScaleType",
                    ImageView.ScaleType.CENTER_INSIDE.ordinal
                )
            }

            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            views.setOnClickPendingIntent(
                rootId,
                PendingIntent.getActivity(context, 0, openAppIntent, flags)
            )

            views.setOnClickPendingIntent(
                btnPrevId,
                buildBroadcastIntent(context, ACTION_PREV, 1, flags)
            )
            views.setOnClickPendingIntent(
                btnPlayId,
                buildBroadcastIntent(context, ACTION_TOGGLE, 2, flags)
            )
            views.setOnClickPendingIntent(
                btnNextId,
                buildBroadcastIntent(context, ACTION_NEXT, 3, flags)
            )

            manager.updateAppWidget(appWidgetId, views)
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

        private fun getRoundedCornerBitmap(bitmap: Bitmap, radiusPx: Float): Bitmap {
            val size = 160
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

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return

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
        }
    }

    private fun dispatchMediaKey(context: Context, keyCode: Int) {
        val mediaIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
            component = ComponentName(context, MediaButtonReceiver::class.java)
            putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        }
        context.sendBroadcast(mediaIntent)
    }
}