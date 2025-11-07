import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import '../services/api.dart';
import '../services/face_service.dart';
import '../l10n/app_localizations.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  final LocalAuthentication _localAuth = LocalAuthentication();
  @override
  void initState() {
    super.initState();
    // Check for navigation arguments (e.g., pre-fill studentCode after register)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args.containsKey('studentCode')) {
        _userController.text = args['studentCode'] ?? '';
      }
    });
  }

  @override
  void dispose() {
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  

  Future<void> _onFingerprintPressed() async {
    try {
      // Kiểm tra cờ biometric trước khi cho phép đăng nhập nhanh
      final enabled = await Api.isBiometricEnabled();
      if (!enabled) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Biometric login is disabled. Please enable it in settings.')));
        return;
      }
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck && !isSupported) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fingerprint not available on this device')));
        return;
      }
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Please authenticate with your fingerprint to sign in',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!didAuthenticate) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fingerprint authentication failed')));
        return;
      }
      // Lấy token đã lưu (sau khi đăng nhập bằng mật khẩu thành công)
      final token = await Api.getToken();
      if (token != null && token.isNotEmpty) {
        if (mounted) Navigator.of(context).pushReplacementNamed('/dashboard');
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No saved session. Please sign in once with your password to enable biometric sign-in.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fingerprint error: $e')));
    }
  }

  Future<void> _onFacePressed() async {
    // Trước khi cho phép đăng nhập khuôn mặt, kiểm tra cờ biometric
    final enabled = await Api.isBiometricEnabled();
    if (!enabled) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Biometric login is disabled. Please enable it in settings.')));
      return;
    }
    // Face recognition sign-in flow (capture -> embedding -> server match -> token)
    try {
      final code = _userController.text.trim();
      if (code.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter student code/email before using face-recognition')));
        return;
      }

      // Capture photo
      final picker = ImagePicker();
      final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
      if (photo == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No image captured or permission denied')));
        return;
      }

      if (mounted) setState(() => _loading = true);

      final bytes = await photo.readAsBytes();
      // compute embedding
      final emb = await FaceService.instance.getEmbeddingFromBytes(bytes);

      // send to server for authoritative matching and token issuance
      // If user entered a code, prefer targeted login; otherwise use global search endpoint
      final path = code.isNotEmpty ? '/api/auth/face-login' : '/api/auth/face-login-global';
      final body = code.isNotEmpty ? {'studentCode': code, 'embedding': emb} : {'embedding': emb};
      final resp = await Api.post(path, body);
      if (resp.statusCode == 200) {
        try {
          final data = resp.body.isNotEmpty ? jsonDecode(resp.body) : null;
          if (data != null && data['need2fa'] == true) {
            // prompt for TOTP code and re-submit
            final totp = await showDialog<String?>(
              context: context,
              builder: (ctx) {
                final ctrl = TextEditingController();
                return AlertDialog(
                  title: const Text('Two-factor authentication'),
                  content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit code')),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
                    ElevatedButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: const Text('Verify')),
                  ],
                );
              },
            );
            if (totp == null || totp.isEmpty) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('2FA code required')));
              return;
            }
            // re-submit including totp
            final body2 = Map<String, dynamic>.from(body);
            body2['totp'] = totp;
            final resp2 = await Api.post(path, body2).timeout(const Duration(seconds: 8));
            if (resp2.statusCode == 200) {
              final data2 = resp2.body.isNotEmpty ? jsonDecode(resp2.body) : null;
              final token = data2 != null ? data2['token'] : null;
              if (token != null) await Api.setToken(token);
              if (mounted) Navigator.of(context).pushReplacementNamed('/dashboard');
              return;
            } else {
              final msg = resp2.body.isNotEmpty ? resp2.body : 'Status ${resp2.statusCode}';
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('2FA verification failed: $msg')));
              return;
            }
          }
          final token = data != null ? data['token'] : null;
          if (token != null) await Api.setToken(token);
          if (mounted) Navigator.of(context).pushReplacementNamed('/dashboard');
          return;
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login response parse error: $e')));
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Face login failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Face auth error: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final identifier = _userController.text.trim();
    final password = _passwordController.text;
    try {
      final isEmail = identifier.contains('@');
      final body = isEmail ? {'email': identifier, 'password': password} : {'studentCode': identifier, 'password': password};
      final resp = await Api.post('/api/auth/login', body).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        // If server indicates 2FA is required, prompt for TOTP code and re-submit
        if (data != null && data['need2fa'] == true) {
          final totp = await showDialog<String?>(
            context: context,
            builder: (ctx) {
              final ctrl = TextEditingController();
              return AlertDialog(
                title: const Text('Two-factor authentication'),
                content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit code')),
                actions: [
                  TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
                  ElevatedButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: const Text('Verify')),
                ],
              );
            },
          );
          if (totp == null || totp.isEmpty) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('2FA code required')));
            return;
          }
          // submit login again including totp
          final body2 = Map<String, dynamic>.from(body);
          body2['totp'] = totp;
          final resp2 = await Api.post('/api/auth/login', body2).timeout(const Duration(seconds: 8));
          if (resp2.statusCode == 200) {
            final data2 = jsonDecode(resp2.body);
            final token = data2['token'];
            if (token != null) await Api.setToken(token);
            try {
              final can = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
              if (can) await Api.setBiometricEnabled(true);
            } catch (_) {}
            if (mounted) Navigator.of(context).pushReplacementNamed('/dashboard');
            return;
          } else {
            final msg = resp2.body.isNotEmpty ? resp2.body : 'Status ${resp2.statusCode}';
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('2FA verification failed: $msg')));
            return;
          }
        }

        final token = data['token'];
        if (token != null) await Api.setToken(token);
        // enable biometric by default if device supports it
        try {
          final can = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
          if (can) await Api.setBiometricEnabled(true);
        } catch (_) {}
        if (mounted) Navigator.of(context).pushReplacementNamed('/dashboard');
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: size.width < 600 ? size.width : 520),
                child: Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 12,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: Colors.indigo.shade700,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(Icons.school, color: Colors.white, size: 40),
                              ),
                              const SizedBox(height: 12),
                              Text(AppLocalizations.of(context).t('app_title'), style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 8),
                              Text(AppLocalizations.of(context).t('sign_in_to_continue'), style: Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _userController,
                                decoration: InputDecoration(
                                  labelText: AppLocalizations.of(context).t('email_or_code'),
                                  prefixIcon: const Icon(Icons.person),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? AppLocalizations.of(context).t('email_or_code') : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  decoration: InputDecoration(
                                    labelText: AppLocalizations.of(context).t('password'),
                                    prefixIcon: const Icon(Icons.lock),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                    ),
                                  ),
                                validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context).t('password') : null,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.of(context).pushNamed('/forgot-password'),
                                    child: Text(AppLocalizations.of(context).t('forgot_password')),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        onPressed: _onFingerprintPressed,
                                        icon: const Icon(Icons.fingerprint, size: 28),
                                        tooltip: 'Sign in with fingerprint',
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        onPressed: _onFacePressed,
                                        icon: const Icon(Icons.face, size: 28),
                                        tooltip: 'Sign in with face',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: _loading ? null : _submit,
                                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                      child: _loading
                                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : Text(AppLocalizations.of(context).t('sign_in')),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            const SizedBox(width: 8),
                            Text(AppLocalizations.of(context).t('or_continue_with'), style: const TextStyle(color: Colors.grey)),
                            const SizedBox(width: 8),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(onPressed: () {}, icon: const Icon(Icons.facebook, color: Colors.blue)),
                            IconButton(onPressed: () {}, icon: const Icon(Icons.g_mobiledata, color: Colors.red)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(AppLocalizations.of(context).t('dont_have_account')),
                            TextButton(onPressed: () => Navigator.of(context).pushNamed('/register'), child: Text(AppLocalizations.of(context).t('sign_up'))),
                          ],
                        )
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

