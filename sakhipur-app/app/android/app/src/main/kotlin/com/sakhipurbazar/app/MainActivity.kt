package com.sakhipurbazar.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // "orders" channel with HIGH importance = push notifications pop up on screen with sound.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            val ch = NotificationChannel("orders", "Orders & offers", NotificationManager.IMPORTANCE_HIGH)
            ch.enableVibration(true)
            nm?.createNotificationChannel(ch)
        }
    }
}
