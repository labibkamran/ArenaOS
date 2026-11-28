// Hosts Flutter and forwards arenaos:// deep links (cold start and while running) over a method channel
package com.example.nascon_commitcrew

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arenaos/deeplink").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "initialLink") result.success(intent?.data?.toString()) else result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.data?.let { channel?.invokeMethod("onLink", it.toString()) }
    }
}
