import 'dart:convert';

import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';
import 'face_enroll_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _classCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // validate and show immediate feedback so user knows the press was received
    if (!_formKey.currentState!.validate()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fix form errors')));
      return;
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submitting...')));
    setState(() => _loading = true);

    // Use lowercase keys that match backend expectations
    final payload = {
      'studentCode': _codeCtrl.text.trim(),
      'fullName': _nameCtrl.text.trim(),
      'className': _classCtrl.text.trim(),
      'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      // password is optional and may be handled later by backend
      'password': _passwordCtrl.text,
    };

    try {
      final resp = await Api.post('/api/students', payload).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 201 || resp.statusCode == 200) {
        String idText = '';
        try {
          final body = jsonDecode(resp.body);
          if (body is Map && body.containsKey('id')) idText = body['id'].toString();
        } catch (_) {}
        if (!mounted) return;
        // Show a quick confirmation then navigate to the login screen
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(idText.isEmpty ? 'Student created successfully.' : 'Student created (id: $idText).')));
        // Small delay so user sees the message, then go to login and pre-fill the student code
        await Future.delayed(const Duration(milliseconds: 700));
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/', arguments: {'studentCode': _codeCtrl.text.trim()});
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return AdminScaffold(
      title: '',
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF2575FC), Color(0xFF6A11CB)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width < 700 ? width : 680),
              child: Card(
                elevation: 14,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      const Text('Create an account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      const Text('Register a new student and enroll face data later', style: TextStyle(color: Colors.black54)),
                      const SizedBox(height: 16),

                      // avatar + camera placeholder
                      InkWell(
                        onTap: () async {
                          // When tapping avatar, create the student immediately (if form valid)
                          if (!_formKey.currentState!.validate()) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill required fields before enrolling face')));
                            return;
                          }
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Creating account...')));
                          setState(() => _loading = true);
                          final payload = {
                            'studentCode': _codeCtrl.text.trim(),
                            'fullName': _nameCtrl.text.trim(),
                            'className': _classCtrl.text.trim(),
                            'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
                            'password': _passwordCtrl.text,
                          };
                          try {
                            final resp = await Api.post('/api/students', payload).timeout(const Duration(seconds: 10));
                            if (resp.statusCode == 201 || resp.statusCode == 200) {
                              String idText = '';
                              try {
                                final body = jsonDecode(resp.body);
                                if (body is Map && body.containsKey('id')) idText = body['id'].toString();
                              } catch (_) {}
                              if (!mounted) return;
                              // If we have an id, navigate to face enrollment for that student
                              final sid = idText.isNotEmpty ? idText : null;
                              if (sid != null) {
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => FaceEnrollScreen(studentId: sid))).then((enrolled) {
                                  // After enrollment, if enrolled==true we can navigate to login or stay. Show a message.
                                  if (enrolled == true && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Face enrollment completed')));
                                    Navigator.of(context).pushReplacementNamed('/', arguments: {'studentCode': _codeCtrl.text.trim()});
                                  }
                                });
                              } else {
                                // No id returned; just show success and return to login
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Student created.')));
                                await Future.delayed(const Duration(milliseconds: 700));
                                if (!mounted) return;
                                Navigator.of(context).pushReplacementNamed('/', arguments: {'studentCode': _codeCtrl.text.trim()});
                              }
                            } else {
                              final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $msg')));
                            }
                          } catch (e) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                          } finally {
                            if (mounted) setState(() => _loading = false);
                          }
                        },
                        child: CircleAvatar(
                          radius: 44,
                          backgroundColor: Colors.indigo.shade100,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const [Icon(Icons.camera_alt, size: 28, color: Colors.indigo), SizedBox(height: 6), Text('Add photo', style: TextStyle(fontSize: 12))],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _codeCtrl,
                              decoration: const InputDecoration(labelText: 'Student code', border: OutlineInputBorder()),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Please enter student code' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder()),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Please enter full name' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _classCtrl,
                              decoration: const InputDecoration(labelText: 'Class', border: OutlineInputBorder()),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _emailCtrl,
                              decoration: const InputDecoration(labelText: 'Email (optional)', border: OutlineInputBorder()),
                              keyboardType: TextInputType.emailAddress,
                              validator: (v) {
                                if (v != null && v.isNotEmpty) {
                                  final re = RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$");
                                  if (!re.hasMatch(v)) return 'Enter a valid email';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                  labelText: 'Password (optional)',
                                  border: const OutlineInputBorder(),
                                  suffixIcon: IconButton(
                                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                  )),
                              validator: (v) {
                                if (v != null && v.isNotEmpty && v.length < 6) return 'Password must be ≥6 chars';
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirmCtrl,
                              obscureText: _obscureConfirm,
                              decoration: InputDecoration(
                                labelText: 'Confirm password',
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                ),
                              ),
                              validator: (v) {
                                if (_passwordCtrl.text.isNotEmpty && v != _passwordCtrl.text) return 'Passwords do not match';
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: const Icon(Icons.person_add),
                                    label: _loading ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Create account'),
                                    onPressed: _loading ? null : _submit,
                                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextButton(onPressed: () => Navigator.of(context).pushReplacementNamed('/'), child: const Text('Back to sign in')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
