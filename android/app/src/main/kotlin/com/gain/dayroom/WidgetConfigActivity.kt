package com.gain.dayroom

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.widget.ArrayAdapter
import android.widget.ListView

class WidgetConfigActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        val widgetId = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        val manager = AppWidgetManager.getInstance(this)
        val forCharacter = manager.getAppWidgetInfo(widgetId)?.provider?.className == CharacterWidgetProvider::class.java.name
        val p = Widgets.prefs(this)

        val ids = ArrayList<String>()
        val labels = ArrayList<String>()
        if (forCharacter) {
            setTitle(R.string.widget_pick_character)
            val pals = Widgets.pals(p)
            if (pals.isNotEmpty()) {
                ids.add("@main")
                labels.add(getString(R.string.widget_follow_main))
            }
            for (c in pals) {
                ids.add(c.id)
                labels.add("${c.emoji}  ${c.name}")
            }
        } else {
            setTitle(R.string.widget_pick_room)
            for (r in Widgets.rooms(p)) {
                ids.add(r.id)
                labels.add("${r.emoji}  ${r.title}  ·  ${Widgets.label(r)}")
            }
        }
        if (ids.isEmpty()) {
            setTitle(if (forCharacter) R.string.widget_no_character else R.string.widget_no_room)
            return
        }

        val list = ListView(this)
        list.adapter = ArrayAdapter(this, android.R.layout.simple_list_item_1, labels)
        list.setOnItemClickListener { _, _, pos, _ ->
            p.edit().putString(Widgets.pickKey(widgetId), ids[pos]).apply()
            Widgets.render(this, manager, widgetId)
            Widgets.scheduleNext(this)
            setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
            finish()
        }
        setContentView(list)
    }
}
