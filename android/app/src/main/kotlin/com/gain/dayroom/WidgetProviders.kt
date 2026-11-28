package com.gain.dayroom

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

open class DayroomWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) Widgets.render(context, manager, id)
        Widgets.scheduleNext(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        Widgets.render(context, manager, id)
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val e = Widgets.prefs(context).edit()
        for (id in ids) {
            e.remove(Widgets.pickKey(id)).remove(Widgets.tapKey(id)).remove(Widgets.lineKey(id))
        }
        e.apply()
    }
}

class RoomWidgetProvider : DayroomWidgetProvider()

class StealthWidgetProvider : DayroomWidgetProvider()

class CharacterWidgetProvider : DayroomWidgetProvider()
