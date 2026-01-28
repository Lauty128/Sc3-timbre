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
    private lateinit var handler: Handler
    private var intervalMillis: Long = 30000

    companion object {
        @Volatile
        var isRunning = false
    }

    override fun onCreate() {
        super.onCreate()

        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
        handler = Handler(Looper.getMainLooper())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (isRunning) {
            Log.d("LocationService", "Service already running, ignoring start")
            return START_STICKY
        }

        isRunning = true

        intervalMillis = (intent?.getIntExtra("interval", 30) ?: 30) * 1000L

        startForeground(1, createNotification())
        startLoop()
        
        return START_STICKY
    }

    private fun startLoop() {
        handler.post(object : Runnable {
            override fun run() {
                getLocation()
                handler.postDelayed(this, intervalMillis)
            }
        })
    }

    private fun getLocation() {
        if (
            ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        actualizarUbicacion();
    }

    private fun enviarUbicacion(location: Location) {
        val lat = location.latitude
        val lng = location.longitude

        // 🔥 ACA LLAMAS A TU API
        // Podés usar Retrofit, OkHttp, etc.
        // No uses Dart acá, esto es nativo
    }

    private fun actualizarUbicacion() {
        // Flutter guarda con prefijo "flutter."
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val idUsuario = prefs.getLong("flutter.idusuario", -1L)

        prefs.edit()
            .putLong("last_location_update", System.currentTimeMillis())
            .apply()

        if (idUsuario == -1L) {
            Log.e("LocationService", "idusuario no encontrado")
            return
        }

        if (
            ActivityCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
            != PackageManager.PERMISSION_GRANTED
        ) {
            Log.e("LocationService", "Permiso de ubicación no otorgado")
            return
        }

        fusedLocationClient.lastLocation.addOnSuccessListener { location ->
            if (location == null) {
                Log.e("LocationService", "Ubicación null")
                return@addOnSuccessListener
            }

            val lat = location.latitude
            val lon = location.longitude

            Log.d("LocationService", "📍 BG LOCATION: $lat, $lon")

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

                    val code = conn.responseCode
                    Log.d("LocationService", "Respuesta API: $code")

                    conn.disconnect()
                } catch (e: Exception) {
                    Log.e("LocationService", "Error API", e)
                }
            }.start()
        }
    }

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

        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("Timbre activo")
            .setContentText("Actualizando ubicación…")
            .setSmallIcon(R.mipmap.ic_launcher)
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }
}
