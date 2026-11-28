package com.gain.dayroom

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.net.Uri
import android.text.SpannableString
import android.text.Spanned
import android.text.style.RelativeSizeSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

data class Room(
    val id: String,
    val title: String,
    val y: Int,
    val m: Int,
    val d: Int,
    val countdown: Boolean,
    val emoji: String,
    val showIcon: Boolean,
    val color: Int,
    val photo: String?,
    val focusY: Double,
    val overlayColor: Int,
    val overlayOpacity: Double,
    val charId: String?,
)

data class Pal(
    val id: String,
    val name: String,
    val emoji: String,
    val icon: String?,
    val lines: JSONObject,
)

object Widgets {
    const val REVEAL_MS = 5_000L
    const val DOUBLE_TAP_MS = 1_200L
    private const val REQ_TICK = 7100

    val providers = listOf(
        RoomWidgetProvider::class.java,
        StealthWidgetProvider::class.java,
        CharacterWidgetProvider::class.java,
    )

    fun prefs(context: Context): SharedPreferences = HomeWidgetPlugin.getData(context)

    fun pickKey(widgetId: Int) = "w_pick_$widgetId"
    fun tapKey(widgetId: Int) = "w_tap_$widgetId"
    fun lineKey(widgetId: Int) = "w_line_$widgetId"

    fun rooms(p: SharedPreferences): List<Room> {
        val arr = runCatching { JSONArray(p.getString("rooms", "[]") ?: "[]") }.getOrNull() ?: return emptyList()
        val out = ArrayList<Room>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val date = o.optString("date").split("-")
            if (date.size != 3) continue
            out.add(
                Room(
                    id = o.optString("id"),
                    title = o.optString("title"),
                    y = date[0].toIntOrNull() ?: continue,
                    m = date[1].toIntOrNull() ?: continue,
                    d = date[2].toIntOrNull() ?: continue,
                    countdown = o.optString("mode") == "countdown",
                    emoji = o.optString("emoji"),
                    showIcon = o.optBoolean("showIcon", true),
                    color = o.optInt("color", 0xFFD8C6A5.toInt()),
                    photo = o.optString("photo").ifEmpty { null },
                    focusY = o.optDouble("focusY", 0.5),
                    overlayColor = o.optInt("overlayColor", Color.BLACK),
                    overlayOpacity = o.optDouble("overlayOpacity", 0.42),
                    charId = o.optString("charId").ifEmpty { null },
                ),
            )
        }
        return out
    }

    fun pals(p: SharedPreferences): List<Pal> {
        val arr = runCatching { JSONArray(p.getString("chars", "[]") ?: "[]") }.getOrNull() ?: return emptyList()
        val out = ArrayList<Pal>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            out.add(
                Pal(
                    id = o.optString("id"),
                    name = o.optString("name"),
                    emoji = o.optString("emoji"),
                    icon = o.optString("icon").ifEmpty { null },
                    lines = o.optJSONObject("lines") ?: JSONObject(),
                ),
            )
        }
        return out
    }

    fun mainPal(p: SharedPreferences, all: List<Pal>): Pal? =
        all.firstOrNull { it.id == p.getString("mainId", null) } ?: all.firstOrNull()

    private fun today(): Calendar = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }

    private fun daysFromToday(r: Room): Int {
        val t = today()
        val a = Calendar.getInstance().apply {
            clear()
            set(r.y, r.m - 1, r.d)
        }
        val day = 24L * 60 * 60 * 1000
        return ((a.timeInMillis - t.timeInMillis).toDouble() / day).roundToInt()
    }

    fun label(r: Room): String {
        val left = daysFromToday(r)
        if (!r.countdown) {
            val n = -left + 1
            return if (n >= 1) "${n}일" else "D-${1 - n}"
        }
        return when {
            left > 0 -> "D-$left"
            left == 0 -> "D-Day"
            else -> "D+${-left}"
        }
    }

    fun dateText(r: Room) = "${r.y}. ${r.m}. ${r.d}."

    fun bigLabel(r: Room): CharSequence {
        val l = label(r)
        if (!l.endsWith("일")) return l
        val s = SpannableString(l)
        s.setSpan(RelativeSizeSpan(0.42f), l.length - 1, l.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        return s
    }

    fun slot(): String {
        val h = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when (h) {
            in 5..10 -> "morning"
            in 11..13 -> "lunch"
            in 14..17 -> "afternoon"
            in 18..21 -> "evening"
            else -> "night"
        }
    }

    fun lineOf(pal: Pal, index: Int): String {
        val arr = pal.lines.optJSONArray(slot()) ?: return ""
        if (arr.length() == 0) return ""
        return arr.optString(Math.floorMod(index, arr.length()))
    }

    fun tapIntent(context: Context, kind: String, widgetId: Int): PendingIntent {
        val i = Intent(context, WidgetTapActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("dayroom://tap/$kind/$widgetId")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        }
        return PendingIntent.getActivity(
            context, widgetId, i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun refreshAll(context: Context) {
        val m = AppWidgetManager.getInstance(context)
        for (cls in providers) {
            for (id in m.getAppWidgetIds(ComponentName(context, cls))) render(context, m, id)
        }
        scheduleNext(context)
    }

    fun refreshOne(context: Context, widgetId: Int) {
        render(context, AppWidgetManager.getInstance(context), widgetId)
    }

    fun render(context: Context, m: AppWidgetManager, widgetId: Int) {
        val info = m.getAppWidgetInfo(widgetId) ?: return
        val views = when (info.provider.className) {
            RoomWidgetProvider::class.java.name -> renderRoom(context, m, widgetId)
            StealthWidgetProvider::class.java.name -> renderStealth(context, widgetId)
            CharacterWidgetProvider::class.java.name -> renderCharacter(context, widgetId)
            else -> return
        }
        m.updateAppWidget(widgetId, views)
    }

    private fun revealed(p: SharedPreferences, widgetId: Int) =
        System.currentTimeMillis() - p.getLong(tapKey(widgetId), 0L) < REVEAL_MS

    private fun pickedRoom(p: SharedPreferences, widgetId: Int): Room? {
        val id = p.getString(pickKey(widgetId), null) ?: return null
        return rooms(p).firstOrNull { it.id == id }
    }

    private fun renderRoom(context: Context, m: AppWidgetManager, widgetId: Int): RemoteViews {
        val p = prefs(context)
        val v = RemoteViews(context.packageName, R.layout.widget_room)
        v.setOnClickPendingIntent(R.id.root, tapIntent(context, "room", widgetId))
        val r = pickedRoom(p, widgetId)
        if (r == null) {
            v.setTextViewText(R.id.title, context.getString(R.string.widget_room_gone))
            v.setTextViewText(R.id.number, "")
            v.setTextViewText(R.id.caption, context.getString(R.string.widget_pick_again))
            v.setTextColor(R.id.caption, 0x991D1C1A.toInt())
            v.setViewVisibility(R.id.bubble, View.GONE)
            v.setImageViewBitmap(R.id.bg, card(context, m, widgetId, null, 0xFFF5F3EF.toInt()))
            v.setTextColor(R.id.title, 0xFF1D1C1A.toInt())
            return v
        }
        val photo = r.photo?.let { decode(it, 720) }
        v.setImageViewBitmap(R.id.bg, card(context, m, widgetId, photo, r.color, r))
        val ink = if (photo != null) Color.WHITE else 0xFF1D1C1A.toInt()
        val soft = if (photo != null) 0xCCFFFFFF.toInt() else 0x991D1C1A.toInt()
        v.setTextColor(R.id.title, ink)
        v.setTextColor(R.id.number, ink)
        v.setTextColor(R.id.caption, soft)
        v.setTextViewText(R.id.title, if (r.showIcon && r.emoji.isNotEmpty()) "${r.emoji}  ${r.title}" else r.title)
        v.setTextViewText(R.id.number, bigLabel(r))
        v.setTextViewText(R.id.caption, dateText(r))
        if (revealed(p, widgetId)) {
            val all = pals(p)
            val pal = all.firstOrNull { it.id == r.charId } ?: mainPal(p, all)
            val line = pal?.let { lineOf(it, p.getInt(lineKey(widgetId), 0)) }.orEmpty()
            v.setTextViewText(R.id.bubble, if (line.isEmpty()) "${label(r)} · ${dateText(r)}" else "${pal!!.name} · $line")
            v.setViewVisibility(R.id.bubble, View.VISIBLE)
        } else {
            v.setViewVisibility(R.id.bubble, View.GONE)
        }
        return v
    }

    private fun renderStealth(context: Context, widgetId: Int): RemoteViews {
        val p = prefs(context)
        val v = RemoteViews(context.packageName, R.layout.widget_stealth)
        v.setOnClickPendingIntent(R.id.root, tapIntent(context, "stealth", widgetId))
        val r = pickedRoom(p, widgetId)
        v.setTextViewText(R.id.icon, r?.emoji?.ifEmpty { null } ?: "·")
        if (r != null && revealed(p, widgetId)) {
            v.setTextViewText(R.id.bubble, label(r))
            v.setViewVisibility(R.id.bubble, View.VISIBLE)
        } else {
            v.setViewVisibility(R.id.bubble, View.INVISIBLE)
        }
        return v
    }

    fun pickedPal(p: SharedPreferences, widgetId: Int): Pal? {
        val all = pals(p)
        val id = p.getString(pickKey(widgetId), "@main")
        return if (id == "@main") mainPal(p, all) else all.firstOrNull { it.id == id }
    }

    private fun renderCharacter(context: Context, widgetId: Int): RemoteViews {
        val p = prefs(context)
        val v = RemoteViews(context.packageName, R.layout.widget_character)
        v.setOnClickPendingIntent(R.id.root, tapIntent(context, "char", widgetId))
        val pal = pickedPal(p, widgetId)
        if (pal == null) {
            v.setTextViewText(R.id.line, context.getString(R.string.widget_no_character))
            v.setTextViewText(R.id.name, "")
            v.setViewVisibility(R.id.avatar, View.GONE)
            v.setViewVisibility(R.id.emoji, View.GONE)
            return v
        }
        v.setTextViewText(R.id.line, lineOf(pal, p.getInt(lineKey(widgetId), 0)))
        v.setTextViewText(R.id.name, "— ${pal.name}")
        val icon = pal.icon?.let { decode(it, 192) }?.let { circle(it) }
        if (icon != null) {
            v.setImageViewBitmap(R.id.avatar, icon)
            v.setViewVisibility(R.id.avatar, View.VISIBLE)
            v.setViewVisibility(R.id.emoji, View.GONE)
        } else {
            v.setTextViewText(R.id.emoji, pal.emoji)
            v.setViewVisibility(R.id.avatar, View.GONE)
            v.setViewVisibility(R.id.emoji, View.VISIBLE)
        }
        return v
    }

    fun openUri(p: SharedPreferences, kind: String, widgetId: Int): Uri {
        if (kind == "char") {
            val pal = pickedPal(p, widgetId) ?: return Uri.parse("dayroom://home")
            val room = rooms(p).firstOrNull { it.charId == pal.id }
            return Uri.parse(if (room != null) "dayroom://room/${room.id}" else "dayroom://character/${pal.id}")
        }
        val id = p.getString(pickKey(widgetId), null) ?: return Uri.parse("dayroom://home")
        return Uri.parse("dayroom://room/$id")
    }

    fun decode(path: String, maxSide: Int): Bitmap? = runCatching {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, o)
        if (o.outWidth <= 0) return null
        var sample = 1
        while (max(o.outWidth, o.outHeight) / (sample * 2) >= maxSide) sample *= 2
        BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }.getOrNull()

    private fun circle(src: Bitmap): Bitmap {
        val s = min(src.width, src.height)
        val out = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                val mx = android.graphics.Matrix()
                mx.setTranslate(-(src.width - s) / 2f, -(src.height - s) / 2f)
                setLocalMatrix(mx)
            }
        }
        Canvas(out).drawCircle(s / 2f, s / 2f, s / 2f, paint)
        return out
    }

    private fun card(
        context: Context,
        m: AppWidgetManager,
        widgetId: Int,
        photo: Bitmap?,
        color: Int,
        r: Room? = null,
    ): Bitmap {
        val opts = m.getAppWidgetOptions(widgetId)
        val density = context.resources.displayMetrics.density
        val wDp = max(opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 160), 80)
        val hDp = max(opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 160), 80)
        val scale = min(1f, 640f / (max(wDp, hDp) * density))
        val w = (wDp * density * scale).roundToInt()
        val h = (hDp * density * scale).roundToInt()
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(out)
        val radius = 24 * density * scale
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        if (photo == null) {
            paint.color = color
            c.drawRoundRect(rect, radius, radius, paint)
            return out
        }
        val sx = w.toFloat() / photo.width
        val sy = h.toFloat() / photo.height
        val s = max(sx, sy)
        val dx = (w - photo.width * s) / 2f
        val spare = photo.height * s - h
        val dy = -spare * (r?.focusY ?: 0.5).toFloat().coerceIn(0f, 1f)
        val mx = android.graphics.Matrix().apply {
            setScale(s, s)
            postTranslate(dx, dy)
        }
        paint.shader = BitmapShader(photo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(mx) }
        c.drawRoundRect(rect, radius, radius, paint)
        val overlay = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            val base = r?.overlayColor ?: Color.BLACK
            val a = ((r?.overlayOpacity ?: 0.42).coerceIn(0.0, 0.9) * 255).roundToInt()
            this.color = Color.argb(a, Color.red(base), Color.green(base), Color.blue(base))
        }
        c.drawRoundRect(rect, radius, radius, overlay)
        return out
    }

    fun scheduleNext(context: Context) {
        val now = Calendar.getInstance()
        val next = Calendar.getInstance().apply {
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }
        val boundaries = intArrayOf(5, 11, 14, 18, 22, 24)
        val h = now.get(Calendar.HOUR_OF_DAY)
        val target = boundaries.first { it > h }
        if (target == 24) {
            next.add(Calendar.DAY_OF_YEAR, 1)
            next.set(Calendar.HOUR_OF_DAY, 0)
        } else {
            next.set(Calendar.HOUR_OF_DAY, target)
        }
        val i = Intent(context, WidgetTickReceiver::class.java)
        val pending = PendingIntent.getBroadcast(
            context, REQ_TICK, i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarm.setAndAllowWhileIdle(AlarmManager.RTC, next.timeInMillis, pending)
    }
}

class WidgetTickReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Widgets.refreshAll(context)
    }
}
