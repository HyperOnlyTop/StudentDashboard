import 'package:flutter/material.dart';
import '../services/api.dart';
import 'dart:convert';
import '../widgets/admin_scaffold.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({Key? key}) : super(key: key);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _loading = false;
  String? _message;

  Future<void> _submit() async {
    setState(() { _loading = true; _message = null; });
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() { _message = 'Vui lòng nhập email.'; _loading = false; });
      return;
    }
    try {
      final res = await Api.post('/api/auth/forgot-password', {'email': email});
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        setState(() { _message = 'Đã gửi mã xác nhận về email. Kiểm tra hộp thư!'; });
        // Chuyển sang màn hình nhập mã xác nhận
        Navigator.pushReplacementNamed(context, '/reset-password', arguments: email);
      } else {
        setState(() { _message = data['error'] ?? 'Lỗi không xác định'; });
      }
    } catch (e) {
      setState(() { _message = 'Lỗi kết nối máy chủ.'; });
    } finally {
      setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Quên mật khẩu',
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: _loading ? const CircularProgressIndicator() : const Text('Gửi mã xác nhận'),
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(_message!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
