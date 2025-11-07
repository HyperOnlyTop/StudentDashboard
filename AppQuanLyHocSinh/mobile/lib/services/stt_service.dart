import 'dart:async';
import 'package:local_stt/local_stt.dart';

class SttService {
  SttService._private();
  static final SttService instance = SttService._private();

  final StreamController<Map<String, dynamic>> _onResult = StreamController.broadcast();
  Stream<Map<String, dynamic>> get onResult => _onResult.stream;

  StreamSubscription<Map<String, dynamic>>? _pluginSub;
  bool _isListening = false;

  Future<bool> init() async {
    final ok = await LocalStt.init();
    // subscribe to plugin events
    _pluginSub ??= LocalStt.onResult.listen((m) {
      try {
        _onResult.add(m);
      } catch (_) {}
    }, onError: (e) {
      try {
        _onResult.add({'text': '', 'final': true, 'error': e.toString()});
      } catch (_) {}
    });
    return ok;
  }

  Future<void> startListening({String localeId = 'vi-VN'}) async {
    await LocalStt.startListening(localeId: localeId);
    _isListening = true;
  }

  Future<void> stopListening() async {
    await LocalStt.stopListening();
    _isListening = false;
  }

  Future<void> cancel() async {
    await LocalStt.cancel();
    _isListening = false;
  }

  bool get isListening => _isListening;

  void dispose() {
    try {
      _pluginSub?.cancel();
    } catch (_) {}
    try {
      _onResult.close();
    } catch (_) {}
  }
}
