package com.gain.dayroom

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper

class WidgetTapActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val parts = intent?.data?.pathSegments
        val kind = intent?.data?.host?.let { parts?.getOrNull(0) }
        val widgetId = parts?.getOrNull(1)?.toIntOrNull()
        if (kind == null || widgetId == null) {
            finish()
            return
        }
        val p = Widgets.prefs(this)
        val now = System.currentTimeMillis()
        val last = p.getLong(Widgets.tapKey(widgetId), 0L)
        val window = if (kind == "char") Widgets.DOUBLE_TAP_MS else Widgets.REVEAL_MS

        if (now - last < window) {
            p.edit().remove(Widgets.tapKey(widgetId)).apply()
            Widgets.refreshOne(this, widgetId)
            startActivity(
                Intent(this, MainActivity::class.java).apply {
                    action = "es.antonborri.home_widget.action.LAUNCH"
                    data = Widgets.openUri(p, kind, widgetId)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                },
            )
        } else {
            p.edit()
                .putLong(Widgets.tapKey(widgetId), now)
                .putInt(Widgets.lineKey(widgetId), p.getInt(Widgets.lineKey(widgetId), 0) + 1)
                .apply()
            Widgets.refreshOne(this, widgetId)
            if (kind != "char") {
                val app = applicationContext
                Handler(Looper.getMainLooper()).postDelayed({ Widgets.refreshOne(app, widgetId) }, Widgets.REVEAL_MS + 100)
            }
        }
        finish()
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
    }
}
