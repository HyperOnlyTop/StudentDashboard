package com.example.mobile

import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.SecureRandom

/**
 * FingerprintPlugin
 *
 * This is a scaffold plugin that exposes a method channel to capture a fingerprint template
 * from a vendor SDK. Mobile apps and backend expect a base64-encoded byte array representing
 * the fingerprint template. Android's built-in BiometricPrompt DOES NOT expose templates.
 *
 * Replace the stub implementation in `captureFingerprint` with calls to your fingerprint
 * reader vendor SDK (provided by the hardware manufacturer). The current implementation
 * returns a mock random template (base64) so you can test end-to-end.
 */
class FingerprintPlugin: FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
  private lateinit var channel : MethodChannel

  companion object {
    // Register helper for apps that prefer to register in MainActivity.configureFlutterEngine
    fun registerWith(engine: FlutterEngine) {
      val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.example.mobile/fingerprint")
      channel.setMethodCallHandler { call, result ->
        when (call.method) {
          "captureFingerprint" -> {
            try {
              val rnd = SecureRandom()
              val buf = ByteArray(256)
              rnd.nextBytes(buf)
              val base64 = Base64.encodeToString(buf, Base64.NO_WRAP)
              result.success(base64)
            } catch (e: Exception) {
              result.error("capture_error", "Failed to capture fingerprint: ${e.message}", null)
            }
          }
          else -> result.notImplemented()
        }
      }
    }
  }

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel = MethodChannel(binding.binaryMessenger, "com.example.mobile/fingerprint")
    channel.setMethodCallHandler(this)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "captureFingerprint" -> {
        try {
          // --- STUB: replace this with vendor SDK capture code ---
          // Generate a mock template (random bytes) for testing
          val rnd = SecureRandom()
          val buf = ByteArray(256) // mock template length
          rnd.nextBytes(buf)
          val base64 = Base64.encodeToString(buf, Base64.NO_WRAP)
          result.success(base64)
        } catch (e: Exception) {
          result.error("capture_error", "Failed to capture fingerprint: ${e.message}", null)
        }
      }
      else -> result.notImplemented()
    }
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
  }

  // ActivityAware (no-op for now, vendor SDK may require activity binding)
  override fun onAttachedToActivity(binding: ActivityPluginBinding) {}
  override fun onDetachedFromActivityForConfigChanges() {}
  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {}
  override fun onDetachedFromActivity() {}
}
