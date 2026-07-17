package com.splitbot.splitbot

import android.os.Build
import android.view.Display
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private val CHANNEL = "com.splitbot.splitbot/display"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    // Create High Importance Notification Channel for Android 8.0+
    createNotificationChannel()

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "setMaxRefreshRate" -> {
            setMaxRefreshRate()
            result.success(null)
          }
          else -> result.notImplemented()
        }
      }
  }

  private fun createNotificationChannel() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      val channelId = "high_importance_channel"
      val channelName = "High Importance Notifications"
      val channelDescription = "This channel is used for important notification alerts."
      val importance = android.app.NotificationManager.IMPORTANCE_HIGH
      val channel = android.app.NotificationChannel(channelId, channelName, importance).apply {
        description = channelDescription
        enableLights(true)
        enableVibration(true)
        setShowBadge(true)
        lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
      }
      val notificationManager = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
      notificationManager.createNotificationChannel(channel)
    }
  }

  private fun setMaxRefreshRate() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      try {
        val display = window.windowManager.defaultDisplay
        val refreshRates = display.supportedModes.map { it.refreshRate }
        val maxRefreshRate = refreshRates.maxOrNull() ?: 60f

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
          window.attributes?.let {
            it.preferredDisplayModeId = display.supportedModes
              .firstOrNull { mode -> mode.refreshRate == maxRefreshRate }
              ?.modeId ?: 0
            window.attributes = it
          }
        }
      } catch (e: Exception) {
        e.printStackTrace()
      }
    }
  }
}
