package com.example.timbre

import android.Manifest
import android.app.*
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.os.*
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import com.google.android.gms.location.*
import java.net.HttpURLConnection
import java.net.URL

class LocationService : Service() {

    private lateinit var fusedLocationClient: FusedLocationProviderClient
    private lateinit var locationCallback: LocationCallback
    private var lastSentLocation: Location? = null
    private var intervalMillis: Long = 30000

    companion object {
        const val ACTION_STOP = "ACTION_STOP_LOCATION_SERVICE"

        @Volatile
        var isRunning = false
    }

    override fun onCreate() {
        super.onCreate()
        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {

        if (intent?.action == ACTION_STOP) {
            Log.d("LocationService", "🛑 Stop desde notificación")
            stopSelf()
            return START_NOT_STICKY
        }

        if (isRunning) {
            Log.d("LocationService", "Service already running")
            return START_STICKY
        }

        isRunning = true

        intervalMillis = (intent?.getIntExtra("interval", 30) ?: 30) * 1000L

        startForeground(1, createNotification())
        startLocationUpdates()

        return START_STICKY
    }

    private fun startLocationUpdates() {
        val locationRequest = LocationRequest.Builder(
            Priority.PRIORITY_HIGH_ACCURACY,
            intervalMillis
        )
            .setMinUpdateIntervalMillis(intervalMillis)
            .setWaitForAccurateLocation(true)
            .build()

        locationCallback = object : LocationCallback() {
            override fun onLocationResult(result: LocationResult) {
                val location = result.lastLocation ?: return

                // Si el usuario no se movio del lugar (comparando con la ultima ubicacion) no enviamos nada            
                if (lastSentLocation == null || location.distanceTo(lastSentLocation!!) > 10) {
                    lastSentLocation = location
                    enviarUbicacion(location)
                }
            }
        }

        if (
            ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            Log.e("LocationService", "Permiso de ubicación no otorgado")
            return
        }

        fusedLocationClient.requestLocationUpdates(
            locationRequest,
            locationCallback,
            Looper.getMainLooper()
        )
    }

    private fun enviarUbicacion(location: Location) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val idUsuario = prefs.getLong("flutter.idusuario", -1L)

        if (idUsuario == -1L) {
            Log.e("LocationService", "idusuario no encontrado")
            return
        }

        val lat = location.latitude
        val lon = location.longitude

        Log.d("LocationService", "📍 LOCATION BG: $lat, $lon")

        Thread {
            try {
                val url = URL(
                    "https://timbre.sc3.com.ar/api/app-tim-api.php" +
                            "?fn=timActualizarUbicacion" +
                            "&idusuario=$idUsuario" +
                            "&lat=$lat" +
                            "&long=$lon"
                )

                val conn = url.openConnection() as HttpURLConnection
                conn.requestMethod = "GET"
                conn.connectTimeout = 10000
                conn.readTimeout = 10000
                conn.responseCode
                conn.disconnect()

            } catch (e: Exception) {
                Log.e("LocationService", "Error enviando ubicación", e)
            }
        }.start()
    }

    // Crear notificacion de seguimiento
    private fun createNotification(): Notification {
        val channelId = "location_channel"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Seguimiento de ubicación",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }

        // 👉 Intent para STOP
        val stopIntent = Intent(this, LocationService::class.java).apply {
            action = ACTION_STOP
        }

        val stopPendingIntent = PendingIntent.getService(
            this,
            0,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("Timbre activo")
            .setContentText("Compartiendo ubicación…")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .addAction(
                android.R.drawable.ic_media_pause,
                "Detener",
                stopPendingIntent
            )
            .build()
    }

    override fun onDestroy() {
        try {
            fusedLocationClient.removeLocationUpdates(locationCallback)
        } catch (_: Exception) {
        }
        isRunning = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
