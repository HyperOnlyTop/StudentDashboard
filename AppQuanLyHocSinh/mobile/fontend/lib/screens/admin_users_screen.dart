import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  Future<List<dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() async {
    // First verify current session and role
    final me = await Api.get('/api/auth/me', auth: true);
    if (me.statusCode == 401 || me.statusCode == 403) {
      throw Exception('unauthorized');
    }
    if (me.statusCode != 200) {
      throw Exception('Failed to verify session: ${me.statusCode}');
    }
    final m = jsonDecode(me.body);
    final role = (m is Map && (m['user']?['role'] ?? m['user']?['Role']) != null)
        ? (m['user']?['role'] ?? m['user']?['Role']).toString()
        : 'unknown';
    if (role != 'admin') {
      // signed in but not an admin
      throw Exception('forbidden:$role');
    }

    // Ok - user is admin, fetch users list
    final resp = await Api.get('/api/users', auth: true);
    if (resp.statusCode == 200) {
      return jsonDecode(resp.body) as List<dynamic>;
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      // This shouldn't normally happen after /me succeeded, but handle it
      throw Exception('unauthorized');
    }
    throw Exception('Failed to load users: ${resp.statusCode}');
  }

  Future<void> _onEdit(Map<String, dynamic> user) async {
    final String? id = user['Id']?.toString() ?? user['id']?.toString();
    if (id == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User id missing')));
      return;
    }
    final usernameCtrl = TextEditingController(text: user['email'] ?? user['Username'] ?? '');
    final roleCtrl = TextEditingController(text: (user['Role'] ?? user['role'] ?? 'student').toString());
    final action = await showDialog<String?>(context: context, builder: (context) => AlertDialog(
      title: const Text('Edit user'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: usernameCtrl, decoration: const InputDecoration(labelText: 'Username/email')),
        TextField(controller: roleCtrl, decoration: const InputDecoration(labelText: 'Role (admin/student)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop('cancel'), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.of(context).pop('delete'), child: const Text('Delete', style: TextStyle(color: Colors.red))), ElevatedButton(onPressed: () => Navigator.of(context).pop('save'), child: const Text('Save'))],
    ));
    if (action == 'delete') {
      await _delete(id);
      return;
    }
    if (action != 'save') return;
    final payload = { 'username': usernameCtrl.text.trim(), 'role': roleCtrl.text.trim() };
  final resp = await Api.put('/api/users/$id', payload, auth: true);
    if (resp.statusCode == 200) {
      if (mounted) setState(() { _future = _load(); });
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${resp.statusCode}')));
    }
  }

  Future<void> _delete(String id) async {
    try {
      final resp = await Api.delete('/api/users/$id', auth: true);
      if (resp.statusCode == 200) {
        if (mounted) setState(() { _future = _load(); });
      } else {
        final msg = resp.body.isNotEmpty ? _tryExtractError(resp.body) : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete error: $e')));
    }
  }

  String _tryExtractError(String body) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map && parsed['error'] != null) return parsed['error'].toString();
      if (parsed is Map && parsed['message'] != null) return parsed['message'].toString();
      return body;
    } catch (_) {
      return body;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Users',
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            final err = snap.error.toString();
            if (err.contains('unauthorized')) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Unauthorized — please sign in.'),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: () => Navigator.of(context).pushNamed('/login'), child: const Text('Go to Login')),
                ]),
              );
            }
            if (err.contains('forbidden:')) {
              final parts = err.split(':');
              final role = parts.length > 1 ? parts[1] : 'unknown';
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Signed in as "${role}" — admin access required.'),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: () => Navigator.of(context).pushNamed('/login'), child: const Text('Sign in with admin account')),
                ]),
              );
            }
            return Center(child: Text('Error: ${snap.error}'));
          }
          final list = snap.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, idx) {
              final u = list[idx];
              return ListTile(
                title: Text(u['email'] ?? u['Username'] ?? ''),
                subtitle: Text('Role: ${u['Role'] ?? u['role'] ?? 'student'}'),
                trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _onEdit(u)),
              );
            },
          );
        },
      ),
    );
  }
}
