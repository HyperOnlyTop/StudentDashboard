import 'dart:convert';
import 'dart:io' show Platform;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class Api {
  // Lấy danh sách lớp
  static Future<List<String>> getClasses() async {
    final resp = await get('/api/students/classes', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) {
        return data.map((e) => e.toString()).toList();
      }
    }
    return [];
  }

  // Lấy danh sách sinh viên theo lớp
  static Future<List<Map<String, dynamic>>> getStudentsByClass(String className) async {
    final resp = await get('/api/students/classes/$className/students', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) {
        // Normalize DB fields to friendly keys used by UI (name, code, id, class)
        return data.map<Map<String, dynamic>>((e) {
          final m = Map<String, dynamic>.from(e);
          // Accept multiple possible column name casings
          m['id'] = m['Id'] ?? m['id'] ?? null;
          m['code'] = m['StudentCode'] ?? m['studentCode'] ?? m['Code'] ?? m['code'] ?? null;
          m['name'] = m['FullName'] ?? m['fullName'] ?? m['Name'] ?? m['name'] ?? null;
          m['class'] = m['Class'] ?? m['class'] ?? null;
          // Score column (may be null)
          m['score'] = m['Score'] ?? m['score'] ?? null;
          return m;
        }).toList();
      }
    }
    return [];
  }

  // Lấy danh sách môn học
  static Future<List<Map<String, dynamic>>> getCourses() async {
    final resp = await get('/api/students/courses', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) {
        return data.map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e)).toList();
      }
    }
    return [];
  }

  /// Resolve base URL according to platform.
  /// - Android emulator -> 10.0.2.2
  /// - iOS simulator / desktop -> localhost
  /// You can override at build time with --dart-define=API_BASE=<url>
  static String get _envBase {
    const fromEnv = String.fromEnvironment('API_BASE');
    if (fromEnv.isNotEmpty) return fromEnv;
    if (Platform.isAndroid) return 'https://transitional-currishly-norah.ngrok-free.dev';
    return 'http://localhost:3000';
  }

  static String get base => _envBase;

  // token helpers
  // Use flutter_secure_storage for tokens. We keep SharedPreferences for
  // non-sensitive values, but migrate any legacy token into secure storage.
  static final FlutterSecureStorage _secure = const FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _bioKey = 'biometric_enabled';

  static Future<String?> getToken() async {
    // Try secure storage first
    final token = await _secure.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) return token;

    // If no secure token, check legacy SharedPreferences and migrate it
    try {
      final p = await SharedPreferences.getInstance();
      final legacy = p.getString(_tokenKey);
      if (legacy != null && legacy.isNotEmpty) {
        await _secure.write(key: _tokenKey, value: legacy);
        await p.remove(_tokenKey);
        return legacy;
      }
    } catch (_) {
      // ignore migration errors
    }
    return null;
  }

  static Future<void> setToken(String token) async {
    await _secure.write(key: _tokenKey, value: token);
    // remove any legacy copy if present
    try {
      final p = await SharedPreferences.getInstance();
      if (p.containsKey(_tokenKey)) await p.remove(_tokenKey);
    } catch (_) {}
  }

  static Future<void> clearToken() async {
    await _secure.delete(key: _tokenKey);
    try {
      final p = await SharedPreferences.getInstance();
      if (p.containsKey(_tokenKey)) await p.remove(_tokenKey);
    } catch (_) {}
  }

  // Biometric preference helpers (stored in secure storage)
  static Future<bool> isBiometricEnabled() async {
    final v = await _secure.read(key: _bioKey);
    return v == '1';
  }

  /// Helper: clear both biometric flag and token
  static Future<void> clearBiometricSession() async {
    await _secure.delete(key: _bioKey);
    await clearToken();
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled) {
      await _secure.write(key: _bioKey, value: '1');
    } else {
      await _secure.delete(key: _bioKey);
    }
  }

  // HTTP helpers
  static Future<http.Response> post(String path, Map body, {bool auth = false}) async {
    final uri = Uri.parse('$base$path');
    final headers = {'Content-Type': 'application/json'};
    if (auth) {
      final token = await getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return http.post(uri, headers: headers, body: jsonEncode(body));
  }

  static Future<http.Response> put(String path, Map body, {bool auth = false}) async {
    final uri = Uri.parse('$base$path');
    final headers = {'Content-Type': 'application/json'};
    if (auth) {
      final token = await getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return http.put(uri, headers: headers, body: jsonEncode(body));
  }

  static Future<http.Response> patch(String path, Map body, {bool auth = false}) async {
    final uri = Uri.parse('$base$path');
    final headers = {'Content-Type': 'application/json'};
    if (auth) {
      final token = await getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return http.patch(uri, headers: headers, body: jsonEncode(body));
  }

  static Future<http.Response> delete(String path, {bool auth = false}) async {
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{};
    if (auth) {
      final token = await getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return http.delete(uri, headers: headers);
  }

  static Future<http.Response> get(String path, {bool auth = false}) async {
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{};
    if (auth) {
      final token = await getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return http.get(uri, headers: headers);
  }

  // Get current logged-in user's info (expects /api/auth/me)
  static Future<Map<String, dynamic>?> getMe() async {
    try {
      final resp = await get('/api/auth/me', auth: true);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map) return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return null;
  }

  // Patch student's score (admin-only endpoint)
  static Future<Map<String, dynamic>?> patchStudentScore(String studentId, dynamic score) async {
    final body = {'score': score};
    final resp = await patch('/api/students/$studentId/score', body, auth: true);
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      try {
        final data = jsonDecode(resp.body);
        if (data is Map) return Map<String, dynamic>.from(data);
      } catch (_) {}
    }
    throw Exception('Failed to patch student score: ${resp.statusCode}');
  }

  // Delete student's score (admin-only endpoint)
  static Future<bool> deleteStudentScore(String studentId) async {
    final resp = await delete('/api/students/$studentId/score', auth: true);
    return resp.statusCode >= 200 && resp.statusCode < 300;
  }
}
