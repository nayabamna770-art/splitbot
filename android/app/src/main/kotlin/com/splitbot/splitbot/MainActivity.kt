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
