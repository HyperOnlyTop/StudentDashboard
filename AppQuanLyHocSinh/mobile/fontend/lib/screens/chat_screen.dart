import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/tts_service.dart';
import '../l10n/app_localizations.dart';
import '../services/stt_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../widgets/admin_scaffold.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<Map<String, String>> _messages = [];
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  bool _ttsEnabled = false;
  bool _listening = false;
  String _lastStt = '';

  void _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({'role': 'user', 'text': text});
      _loading = true;
      _controller.clear();
    });

    try {
      final resp = await Api.post('/api/app/chat/ai', {'question': text}, auth: true);
      if (resp.statusCode == 200) {
        // ✅ Giải mã JSON từ backend
        final data = json.decode(resp.body);
        final answer = data['answer'] ?? 'Không có phản hồi từ AI.';

        setState(() {
          _messages.add({'role': 'bot', 'text': answer});
          _loading = false;
        });
        // Speak the AI answer if TTS is enabled
        if (_ttsEnabled) {
          try {
            await TtsService.instance.speak(answer);
          } catch (_) {}
        }
      } else {
        setState(() {
          _messages.add({'role': 'bot', 'text': 'Lỗi: ${resp.body.toString()}'});
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _messages.add({
          'role': 'bot',
          'text': AppLocalizations.of(context).t('chat_error'),
        });
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    TtsService.instance.dispose();
  try { SttService.instance.cancel(); } catch (_) {}
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Optional: initialize TTS default language
    TtsService.instance.init();
    // Wire STT service results to input field
    try {
      SttService.instance.onResult.listen((m) {
        try {
          final text = (m['text'] ?? '') as String;
          final isFinal = (m['final'] ?? false) as bool;
          // Keep a copy of the latest transcript so we can finalize it when the user stops.
          _lastStt = text;
          setState(() {
            _controller.text = text;
            _controller.selection = TextSelection.fromPosition(TextPosition(offset: _controller.text.length));
          });
          if (isFinal) {
            // Do NOT stop listening here so the user can continue speaking.
            // Update input with final transcript but let the user decide to send or continue.
            // If you prefer auto-send, uncomment the following lines.
            // if (text.trim().isNotEmpty) _send();
            // keep _listening as true so subsequent speech is captured.
          }
        } catch (_) {}
      });
    } catch (_) {}
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      try { await SttService.instance.stopListening(); } catch (_) {}
      // Finalize the last transcript into the input when the user stops listening.
      setState(() {
        _listening = false;
        if (_lastStt.trim().isNotEmpty) {
          _controller.text = _lastStt;
          _controller.selection = TextSelection.fromPosition(TextPosition(offset: _controller.text.length));
        }
      });
      return;
    }

    // request microphone permission
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).t('microphone_permission_denied'))),
      );
      return;
    }

    final inited = await SttService.instance.init();
    if (!inited) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('STT init failed')),
      );
      return;
    }

    try {
      await SttService.instance.startListening(localeId: 'vi-VN');
      setState(() { _listening = true; });
      // Show a short hint so the user knows how to stop and finalize the text.
    
    } catch (e) {
      setState(() { _listening = false; });
    }
  }

  Widget _buildBubble(Map<String, String> m) {
    final isUser = m['role'] == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 12.0),
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: isUser ? Colors.blueAccent : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12.0),
        ),
        child: Text(
          m['text'] ?? '',
          style: TextStyle(color: isUser ? Colors.white : Colors.black87),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminScaffold(
      title: t.t('chat_title'),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: _messages.length,
              itemBuilder: (c, i) => _buildBubble(_messages[i]),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          SafeArea(
            child: Row(
              children: [
                // TTS toggle button
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: IconButton(
                    icon: Icon(_ttsEnabled ? Icons.volume_up : Icons.volume_off),
                    onPressed: () {
                      setState(() {
                        _ttsEnabled = !_ttsEnabled;
                        TtsService.instance.setMuted(!_ttsEnabled);
                      });
                    },
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(hintText: t.t('chat_placeholder')),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                // Microphone button
                Padding(
                  padding: const EdgeInsets.only(right: 4.0),
                  child: IconButton(
                    icon: Icon(_listening ? Icons.mic : Icons.mic_none, color: _listening ? Colors.red : null),
                    onPressed: _loading ? null : _toggleListening,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: _loading ? null : _send,
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
