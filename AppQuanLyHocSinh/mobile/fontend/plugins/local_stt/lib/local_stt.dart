import 'dart:async';
import 'package:flutter/services.dart';

class LocalStt {
  static final MethodChannel _method = MethodChannel('local_stt_methods');
  static final EventChannel _events = EventChannel('local_stt_events');

  static Stream<Map<String, dynamic>>? _stream;

  static Future<bool> init() async {
    try {
      final r = await _method.invokeMethod('init');
      return r == true;
    } catch (e) {
      return false;
    }
  }

  static Stream<Map<String, dynamic>> get onResult {
    _stream ??= _events
        .receiveBroadcastStream()
        .map((e) => Map<String, dynamic>.from(e as Map));
    return _stream!;
  }

  static Future<void> startListening({String localeId = 'vi-VN'}) async {
    await _method.invokeMethod('start', {'locale': localeId});
  }

  static Future<void> stopListening() async {
    await _method.invokeMethod('stop');
  }

  static Future<void> cancel() async {
    await _method.invokeMethod('cancel');
  }
}
