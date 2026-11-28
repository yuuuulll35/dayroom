package com.gain.dayroom

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: String? = null
    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pending = widgetUri(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dayroom/launch").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dayroom/chars").setMethodCallHandler { call, result ->
            if (call.method != "sync") return@setMethodCallHandler result.notImplemented()
            @Suppress("UNCHECKED_CAST")
            val chars = call.arguments as? List<Map<String, Any?>> ?: emptyList()
            val app = applicationContext
            Thread {
                val paths = runCatching { Conversations.sync(app, chars) }.getOrElse { emptyMap() }
                runOnUiThread { result.success(paths) }
            }.start()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        widgetUri(intent)?.let { channel?.invokeMethod("open", it) }
    }

    private fun widgetUri(intent: Intent?): String? =
        if (intent?.action == "es.antonborri.home_widget.action.LAUNCH") intent.data?.toString() else null
}
