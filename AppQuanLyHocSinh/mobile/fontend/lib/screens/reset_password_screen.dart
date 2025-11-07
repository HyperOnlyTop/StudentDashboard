import 'package:flutter/material.dart';
import '../services/api.dart';
import 'dart:convert';
import '../widgets/admin_scaffold.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String? emailArg;
  const ResetPasswordScreen({Key? key, this.emailArg}) : super(key: key);

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _message;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String && _emailController.text.isEmpty) {
      _emailController.text = arg;
    }
  }

  Future<void> _submit() async {
    setState(() { _loading = true; _message = null; });
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || code.isEmpty || password.isEmpty) {
      setState(() { _message = 'Vui lòng nhập đủ thông tin.'; _loading = false; });
      return;
    }
    try {
      final res = await Api.post('/api/auth/reset-password', {'email': email, 'code': code, 'newPassword': password});
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        setState(() { _message = 'Đổi mật khẩu thành công!'; });
  await Future.delayed(const Duration(seconds: 1));
  // Main app registers the login screen at route '/'
  Navigator.pushReplacementNamed(context, '/');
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
      title: 'Đặt lại mật khẩu',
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
            const SizedBox(height: 12),
            TextField(
              controller: _codeController,
              decoration: const InputDecoration(labelText: 'Mã xác nhận'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
              obscureText: true,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: _loading ? const CircularProgressIndicator() : const Text('Đặt lại mật khẩu'),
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
