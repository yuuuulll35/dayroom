package com.gain.dayroom

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.net.Uri
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import java.io.File
import java.io.FileOutputStream
import kotlin.math.min

object Conversations {
    private const val SIZE = 256
    private const val PREFS = "dayroom_conversations"

    fun shortcutId(charId: String) = "char_$charId"

    fun sync(context: Context, chars: List<Map<String, Any?>>): Map<String, Any> {
        val dir = File(context.filesDir, "avatars").apply { mkdirs() }
        val avatars = LinkedHashMap<String, String>()
        val sigs = LinkedHashMap<String, String>()
        val bitmaps = HashMap<String, Bitmap>()
        for (c in chars) {
            val id = c["id"] as? String ?: continue
            val name = c["name"] as? String ?: continue
            val emoji = c["emoji"] as? String ?: ""
            val icon = c["icon"] as? String
            val stamp = icon?.let { File(it).lastModified() } ?: 0L
            val sig = "$name|$emoji|$icon|$stamp"
            val png = File(dir, "$id.png")
            val sigFile = File(dir, "$id.sig")
            val fresh = png.exists() && sigFile.exists() && runCatching { sigFile.readText() }.getOrNull() == sig
            if (!fresh) {
                val bmp = avatar(icon, emoji)
                FileOutputStream(png).use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
                sigFile.writeText(sig)
                bitmaps[id] = bmp
            }
            avatars[id] = png.absolutePath
            sigs[id] = sig
        }
        dir.listFiles()?.forEach { f -> if (f.nameWithoutExtension !in avatars.keys) f.delete() }

        val max = runCatching { ShortcutManagerCompat.getMaxShortcutCountPerActivity(context) }.getOrDefault(4).coerceAtLeast(1)
        val kept = avatars.keys.take(max)
        val sig = kept.joinToString(";") { "$it=${sigs[it]}" }
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getString("sig", null) != sig) {
            runCatching {
                val stale = ShortcutManagerCompat.getDynamicShortcuts(context).map { it.id }
                    .filter { it.startsWith("char_") && it.removePrefix("char_") !in kept }
                if (stale.isNotEmpty()) ShortcutManagerCompat.removeLongLivedShortcuts(context, stale)
            }
            for (id in kept) {
                val c = chars.firstOrNull { it["id"] == id } ?: continue
                val name = c["name"] as? String ?: continue
                val bmp = bitmaps[id] ?: BitmapFactory.decodeFile(avatars[id]) ?: continue
                val person = Person.Builder().setName(name).setKey(id).setImportant(true)
                    .setIcon(IconCompat.createWithBitmap(bmp)).build()
                val intent = Intent(context, MainActivity::class.java).apply {
                    action = "es.antonborri.home_widget.action.LAUNCH"
                    data = Uri.parse("dayroom://character/$id")
                }
                val shortcut = ShortcutInfoCompat.Builder(context, shortcutId(id))
                    .setShortLabel(name)
                    .setLongLived(true)
                    .setPerson(person)
                    .setIcon(IconCompat.createWithBitmap(bmp))
                    .setIntent(intent)
                    .build()
                runCatching { ShortcutManagerCompat.pushDynamicShortcut(context, shortcut) }
            }
            prefs.edit().putString("sig", sig).apply()
        }
        return mapOf("avatars" to avatars, "shortcuts" to kept)
    }

    private fun avatar(iconPath: String?, emoji: String): Bitmap {
        val out = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
        val c = Canvas(out)
        val r = SIZE / 2f
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#F4EDE3") }
        val photo = iconPath?.let { Widgets.decode(it, SIZE) }
        if (photo != null) {
            val s = min(photo.width, photo.height).toFloat()
            val scale = SIZE / s
            val m = Matrix().apply {
                setScale(scale, scale)
                postTranslate(-(photo.width - s) / 2f * scale, -(photo.height - s) / 2f * scale)
            }
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = BitmapShader(photo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(m) }
            }
            c.drawCircle(r, r, r, bg)
            c.drawCircle(r, r, r, p)
            return out
        }
        c.drawCircle(r, r, r, bg)
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = SIZE * 0.56f
            textAlign = Paint.Align.CENTER
        }
        val fm = tp.fontMetrics
        c.drawText(emoji.ifEmpty { "🐥" }, r, r - (fm.ascent + fm.descent) / 2f, tp)
        return out
    }
}
