package com.example.local_stt

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

class LocalSttPlugin: FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
  private var methodChannel: MethodChannel? = null
  private var eventChannel: EventChannel? = null
  private var activity: Activity? = null
  private var speechRecognizer: SpeechRecognizer? = null
  private var eventSink: EventChannel.EventSink? = null

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    methodChannel = MethodChannel(binding.binaryMessenger, "local_stt_methods")
    methodChannel?.setMethodCallHandler(this)
    eventChannel = EventChannel(binding.binaryMessenger, "local_stt_events")
    eventChannel?.setStreamHandler(object: EventChannel.StreamHandler {
      override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
      }
      override fun onCancel(arguments: Any?) { eventSink = null }
    })
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    methodChannel?.setMethodCallHandler(null)
    methodChannel = null
    eventChannel = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    activity = binding.activity
  }

  override fun onDetachedFromActivityForConfigChanges() { activity = null }
  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) { activity = binding.activity }
  override fun onDetachedFromActivity() { activity = null }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "init" -> { result.success(true) }
      "start" -> {
        val args = call.arguments as? Map<String, Any>
        val locale = args?.get("locale") as? String
        startListening(locale)
        result.success(null)
      }
      "stop" -> { stopListening(); result.success(null) }
      "cancel" -> { stopListening(); result.success(null) }
      else -> result.notImplemented()
    }
  }

  private fun startListening(locale: String?) {
    val act = activity ?: return
    if (speechRecognizer == null) {
      speechRecognizer = SpeechRecognizer.createSpeechRecognizer(act)
      speechRecognizer?.setRecognitionListener(object: RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onError(error: Int) {
          eventSink?.error("stt_error", "Error code $error", null)
        }
        override fun onResults(results: Bundle?) {
          val texts = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
          val text = if (texts != null && texts.size>0) texts[0] else ""
          eventSink?.success(mapOf("text" to text, "final" to true))
        }
        override fun onPartialResults(partialResults: Bundle?) {
          val texts = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
          val text = if (texts != null && texts.size>0) texts[0] else ""
          eventSink?.success(mapOf("text" to text, "final" to false))
        }
        override fun onEvent(eventType: Int, params: Bundle?) {}
      })
    }
    val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
    intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
    if (locale != null) intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
    speechRecognizer?.startListening(intent)
  }

  private fun stopListening() {
    try { speechRecognizer?.stopListening() } catch (e: Exception) {}
    try { speechRecognizer?.cancel() } catch (e: Exception) {}
  }
}
