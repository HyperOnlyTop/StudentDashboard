import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class AdminStudentsScreen extends StatefulWidget {
  const AdminStudentsScreen({super.key});

  @override
  State<AdminStudentsScreen> createState() => _AdminStudentsScreenState();
}

class _AdminStudentsScreenState extends State<AdminStudentsScreen> {
  Future<List<dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() async {
    final resp = await Api.get('/api/students', auth: true);
    if (resp.statusCode == 200) return jsonDecode(resp.body) as List<dynamic>;
    if (resp.statusCode == 401 || resp.statusCode == 403) throw Exception('unauthorized');
    throw Exception('Failed to load students: ${resp.statusCode}');
  }

  Future<void> _create() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final classCtrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Create student'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Student code')),
        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
        TextField(controller: classCtrl, decoration: const InputDecoration(labelText: 'Class')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Create'))],
    ));
    if (ok != true) return;
    final payload = { 'studentCode': codeCtrl.text.trim(), 'fullName': nameCtrl.text.trim(), 'className': classCtrl.text.trim() };
    final resp = await Api.post('/api/students', payload, auth: true);
    if (resp.statusCode == 201) {
      if (mounted) setState(() { _future = _load(); });
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create failed: ${resp.statusCode}')));
    }
  }

  Future<void> _edit(Map<String, dynamic> s) async {
    final id = s['Id']?.toString() ?? s['id']?.toString();
    final codeCtrl = TextEditingController(text: s['StudentCode'] ?? s['studentCode'] ?? '');
    final nameCtrl = TextEditingController(text: s['FullName'] ?? s['fullName'] ?? '');
    final classCtrl = TextEditingController(text: s['Class'] ?? s['class'] ?? '');
    final action = await showDialog<String?>(context: context, builder: (context) => AlertDialog(
      title: const Text('Edit student'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Student code')),
        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
        TextField(controller: classCtrl, decoration: const InputDecoration(labelText: 'Class')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop('cancel'), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.of(context).pop('delete'), child: const Text('Delete', style: TextStyle(color: Colors.red))), ElevatedButton(onPressed: () => Navigator.of(context).pop('save'), child: const Text('Save'))],
    ));
    if (action == 'delete') {
      try {
        final resp = await Api.delete('/api/students/$id', auth: true);
        if (resp.statusCode == 200) {
          if (mounted) setState(() { _future = _load(); });
        } else {
          final msg = resp.body.isNotEmpty ? _tryExtractError(resp.body) : 'Status ${resp.statusCode}';
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $msg')));
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete error: $e')));
      }
      return;
    }
    if (action != 'save') return;
    final payload = { 'studentCode': codeCtrl.text.trim(), 'fullName': nameCtrl.text.trim(), 'className': classCtrl.text.trim() };
    final resp = await Api.put('/api/students/$id', payload, auth: true);
    if (resp.statusCode == 200) {
  if (mounted) setState(() { _future = _load(); });
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${resp.statusCode}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Students',
      floatingActionButton: FloatingActionButton(
        onPressed: _create,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            final err = snap.error.toString();
            if (err.contains('unauthorized')) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Unauthorized — please sign in as an admin.'),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: () => Navigator.of(context).pushNamed('/login'), child: const Text('Go to Login')),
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
              final s = list[idx];
              return ListTile(
                title: Text(s['FullName'] ?? s['fullName'] ?? s['StudentCode'] ?? ''),
                subtitle: Text('${s['StudentCode'] ?? ''} • ${s['Class'] ?? ''}'),
                trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(s)),
              );
            },
          );
        },
      ),
    );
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
}
