import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import 'face_enroll_screen.dart';
import 'package:local_auth/local_auth.dart';
import '../widgets/admin_scaffold.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _bioEnabled = false;
  bool _totpEnabled = false;
  bool _totpLoading = false;
  String? _totpQr;
  String? _totpOtpauth;
  String? _displayName;
  String? _studentId;
  String? _email;
  String? _fullName;
  String? _className;
  String? _phone;

  @override
  void initState() {
    super.initState();
    _loadPref();
    _loadProfile();
  }

  Future<void> _enrollFingerprint() async {
    if (_studentId == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('no_student_selected'))));
      return;
    }

    String base64Template = '';
    try {
      const MethodChannel _channel = MethodChannel('com.example.mobile/fingerprint');
      final res = await _channel.invokeMethod('captureFingerprint');
      if (res is String && res.isNotEmpty) base64Template = res;
    } catch (e) {
      // ignore plugin errors
    }

    if (base64Template.isEmpty) {
      base64Template = base64.encode(utf8.encode('mock_template_${DateTime.now().millisecondsSinceEpoch}'));
    }

    final payload = {
      'data': base64Template,
      'meta': jsonEncode({'source': 'mobile', 'device': 'mobile', 'ts': DateTime.now().toIso8601String()}),
    };

    try {
      final resp = await Api.post('/api/students/${_studentId}/fingerprint', payload, auth: true).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('fingerprint_enrolled_mock'))));
        await _loadPref();
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('enroll_failed')}: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('enroll_error')}: $e')));
    }
  }

  Future<void> _loadProfile() async {
    try {
      final resp = await Api.get('/api/auth/me', auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final parsed = jsonDecode(resp.body);
        if (parsed is Map) {
          final userObj = parsed['user'];
          if (userObj != null) {
            _email = (userObj['email'] ?? userObj['Username'])?.toString();
          }
          final student = parsed['student'];
          if (student is Map) {
            _fullName = (student['FullName'] ?? student['fullName'])?.toString();
            _className = (student['Class'] ?? student['class'])?.toString();
            _phone = (student['Phone'] ?? student['phone'])?.toString();
            _displayName = _fullName ?? (parsed['user']?['email'] as String?);
            final sid = (student['Id'] ?? student['id']);
            _studentId = sid == null ? null : sid.toString();
          } else if (parsed['user'] != null && parsed['user']['email'] != null) {
            _displayName = parsed['user']['email'] as String;
            final uid = parsed['user']['studentId'] ?? parsed['user']['StudentId'];
            if (_studentId == null && uid != null) _studentId = uid.toString();
          }
        }
      }
    } catch (_) {
      // ignore
    }
  }

  Future<void> _loadPref() async {
    final v = await Api.isBiometricEnabled();
    if (mounted) setState(() => _bioEnabled = v);
  }

  Future<void> _toggleBiometric(bool newValue) async {
    if (newValue) {
      try {
        final can = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
        if (!can) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('biometric_not_available'))));
          return;
        }
        final ok = await _localAuth.authenticate(
          localizedReason: 'Confirm to enable biometric sign-in',
          options: const AuthenticationOptions(biometricOnly: true),
        );
        if (!ok) return;
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('biometric_error')}: $e')));
        return;
      }
    } else {
      // If disabling biometric sign-in, only clear the biometric flag
      // Do NOT delete the auth token here — removing the token will drop roles (admin) and log the user out.
      await Api.setBiometricEnabled(false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('biometric_disabled'))));
      // Return early because we already set the flag
      if (mounted) setState(() => _bioEnabled = false);
      return;
    }
    await Api.setBiometricEnabled(newValue);
    if (mounted) setState(() => _bioEnabled = newValue);
  }

  Future<void> _logout() async {
    // KHÔNG xóa token để cho phép đăng nhập lại bằng vân tay
    // Nếu muốn xóa vân tay, hãy thêm nút riêng để gọi Api.clearToken()
    if (mounted) Navigator.of(context).pushReplacementNamed('/');
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLocalizations.of(context).t('settings'),
      actions: [IconButton(onPressed: _logout, icon: const Icon(Icons.logout), tooltip: AppLocalizations.of(context).t('sign_out'))],
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_displayName == null ? AppLocalizations.of(context).t('welcome') : '${AppLocalizations.of(context).t('welcome')}, ${_displayName!}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(context).t('quick_access')),
            const SizedBox(height: 20),
            SwitchListTile(
              title: Text(AppLocalizations.of(context).t('enable_biometric')),
              value: _bioEnabled,
              onChanged: (v) => _toggleBiometric(v),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            ListTile(
              title: Text(AppLocalizations.of(context).t('language')),
              trailing: DropdownButton<String>(
                value: Localizations.localeOf(context).languageCode,
                items: [
                  DropdownMenuItem(value: 'en', child: Text(AppLocalizations.of(context).t('english'))),
                  DropdownMenuItem(value: 'vi', child: Text(AppLocalizations.of(context).t('vietnamese'))),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    StudentApp.of(context)?.setLocale(Locale(v));
                  });
                },
              ),
            ),

            ElevatedButton.icon(
              onPressed: _enrollFingerprint,
              icon: const Icon(Icons.fingerprint),
              label: Text(AppLocalizations.of(context).t('enroll_fingerprint')),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _studentId == null
                  ? null
                  : () async {
                      final res = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FaceEnrollScreen(studentId: _studentId!)));
                      if (res == true) {
                        await _loadProfile();
                      }
                    },
              icon: const Icon(Icons.face),
              label: Text(AppLocalizations.of(context).t('enroll_face')),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _editAccount(),
              icon: const Icon(Icons.person),
              label: Text(AppLocalizations.of(context).t('update_account')),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _totpLoading ? null : () => _startTOTPSetup(),
              icon: const Icon(Icons.security),
              label: Text(_totpEnabled ? AppLocalizations.of(context).t('2fa_enabled') : AppLocalizations.of(context).t('enable_2fa')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editAccount() async {
    final emailCtrl = TextEditingController(text: _email ?? '');
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final fullNameCtrl = TextEditingController(text: _fullName ?? '');
    final classCtrl = TextEditingController(text: _className ?? '');
    final phoneCtrl = TextEditingController(text: _phone ?? '');

    final action = await showDialog<String?>(context: context, builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context).t('update_account_profile_title')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: fullNameCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('full_name'))),
          const SizedBox(height: 8),
          TextField(controller: classCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('class'))),
          const SizedBox(height: 8),
          TextField(controller: phoneCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('phone'))),
          const SizedBox(height: 8),
          TextField(controller: emailCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('email'))),
          const SizedBox(height: 8),
          TextField(controller: currentCtrl, obscureText: true, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('current_password'))),
          const SizedBox(height: 8),
          TextField(controller: newCtrl, obscureText: true, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('new_password'))),
          const SizedBox(height: 8),
          TextField(controller: confirmCtrl, obscureText: true, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('confirm_new_password'))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop('cancel'), child: Text(AppLocalizations.of(context).t('cancel'))),
        ElevatedButton(onPressed: () => Navigator.of(context).pop('save'), child: Text(AppLocalizations.of(context).t('save'))),
      ],
    ));

    if (action != 'save') return;
    final email = emailCtrl.text.trim();
    final current = currentCtrl.text;
    final nw = newCtrl.text;
    final confirm = confirmCtrl.text;
    if (nw.isNotEmpty && nw != confirm) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('new_passwords_mismatch'))));
      return;
    }
    final payload = <String, dynamic>{};
    if (email.isNotEmpty) payload['username'] = email;
    if (nw.isNotEmpty) {
      payload['currentPassword'] = current;
      payload['newPassword'] = nw;
    } else if (email.isNotEmpty) {
      // changing email still requires current password for safety if user has a password
      if (current.isNotEmpty) payload['currentPassword'] = current;
    }
    // student profile fields
    final fn = fullNameCtrl.text.trim();
    final cls = classCtrl.text.trim();
    final ph = phoneCtrl.text.trim();
    if (fn.isNotEmpty) payload['fullName'] = fn;
    if (cls.isNotEmpty) payload['className'] = cls;
    if (ph.isNotEmpty) payload['phone'] = ph;

    try {
      final resp = await Api.put('/api/auth/me', payload, auth: true).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('account_updated'))));
          await _loadProfile();
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('update_failed')}: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('error')}: $e')));
    }
  }

  Future<void> _startTOTPSetup() async {
    if (mounted) setState(() => _totpLoading = true);
    try {
      final resp = await Api.post('/api/auth/totp/setup', {}, auth: true).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        try {
          final parsed = jsonDecode(resp.body);
          _totpQr = parsed['qr'] as String?;
          _totpOtpauth = parsed['otpauth'] as String?;
          if (mounted) await _showTOTPDialog();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('totp_parse_failed')}: $e')));
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('totp_setup_failed')}: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('totp_setup_error')}: $e')));
    } finally {
      if (mounted) setState(() => _totpLoading = false);
    }
  }

  Future<void> _showTOTPDialog() async {
    final tokenCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).t('totp_setup_title')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_totpQr != null) ...[
                Builder(builder: (_) {
                  try {
                    final parts = _totpQr!.split(',');
                    final b64 = parts.length > 1 ? parts[1] : parts[0];
                    final bytes = base64Decode(b64);
                    return Image.memory(bytes, width: 200, height: 200);
                  } catch (_) {
                    return const SizedBox.shrink();
                  }
                }),
                const SizedBox(height: 8),
              ],
              if (_totpOtpauth != null) Text(AppLocalizations.of(context).t('totp_qr_hint'), textAlign: TextAlign.center),
              if (_totpOtpauth != null) SelectableText(_totpOtpauth!, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              TextField(controller: tokenCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: AppLocalizations.of(context).t('enter_6digit'))),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(AppLocalizations.of(context).t('cancel'))),
          ElevatedButton(
            onPressed: () async {
              final token = tokenCtrl.text.trim();
              if (token.isEmpty) return;
              final ok = await _verifyTOTP(token);
              if (ok && mounted) Navigator.of(ctx).pop();
            },
            child: Text(AppLocalizations.of(context).t('verify_enable')),
          ),
        ],
      ),
    );
    tokenCtrl.dispose();
  }

  Future<bool> _verifyTOTP(String token) async {
    try {
      final resp = await Api.post('/api/auth/totp/verify', {'token': token}, auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        if (mounted) {
          setState(() => _totpEnabled = true);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('two_factor_enabled'))));
        }
        return true;
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('totp_verify_failed')}: $msg')));
        return false;
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppLocalizations.of(context).t('error_verifying_totp')}: $e')));
      return false;
    }
  }
}
