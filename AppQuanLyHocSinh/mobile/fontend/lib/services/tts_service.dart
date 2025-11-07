import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  TtsService._privateConstructor();
  static final TtsService instance = TtsService._privateConstructor();

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _muted = false;

  Future<void> init({String? language}) async {
    if (_initialized) return;
    try {
      await _tts.setSharedInstance(true);
    } catch (_) {}
    if (language != null) {
      try {
        await _tts.setLanguage(language);
      } catch (_) {}
    }
    // Optional: tune voice/pitch/rate defaults
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.45);
    _initialized = true;
  }

  Future<void> speak(String text) async {
    if (!_initialized) await init();
    if (_muted) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      // ignore errors to avoid crashing UI
      // print('TTS speak error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  void setMuted(bool v) {
    _muted = v;
  }

  bool get isMuted => _muted;

  Future<void> dispose() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
