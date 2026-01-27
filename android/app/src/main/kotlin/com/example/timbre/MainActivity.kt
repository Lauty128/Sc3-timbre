package com.example.timbre

import android.content.Intent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "location_background_service"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val interval = call.argument<Int>("interval") ?: 30
                        startLocationService(interval)
                        result.success(null)
                    }
                    "stop" -> {
                        stopLocationService()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startLocationService(interval: Int) {
        val intent = Intent(this, LocationService::class.java)
        intent.putExtra("interval", interval)

        ContextCompat.startForegroundService(this, intent)
    }

    private fun stopLocationService() {
        val intent = Intent(this, LocationService::class.java)
        stopService(intent)
    }
}
