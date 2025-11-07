import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  Future<List<dynamic>>? _future;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    try {
      final resp = await Api.get('/api/auth/me', auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final parsed = jsonDecode(resp.body);
        final user = parsed['user'];
        if (user != null) {
          final role = (user['role'] ?? user['Role'] ?? '').toString().toLowerCase();
          if (mounted) setState(() => _isAdmin = role == 'admin');
        }
      }
    } catch (_) {}
  }

  Future<void> _createNews() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final imageCtrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Create news'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
        TextField(controller: bodyCtrl, decoration: const InputDecoration(labelText: 'Body')),
        TextField(controller: imageCtrl, decoration: const InputDecoration(labelText: 'Image URL (optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Create'))],
    ));
    if (ok != true) return;
    final payload = { 'title': titleCtrl.text.trim(), 'body': bodyCtrl.text.trim(), 'image': imageCtrl.text.trim() };
    try {
      final resp = await Api.post('/api/app/news', payload, auth: true);
      if (resp.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('News created')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create failed: ${resp.statusCode}')));
      }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create error: $e'))); }
  }

  Future<List<dynamic>> _load() async {
    final resp = await Api.get('/api/app/news');
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      return data['news'] as List<dynamic>;
    }
    throw Exception('Failed to load news: ${resp.statusCode}');
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'News',
      floatingActionButton: _isAdmin ? FloatingActionButton.extended(onPressed: _createNews, icon: const Icon(Icons.add), label: const Text('Tạo')) : null,
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          final list = snap.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, idx) {
              final n = list[idx];
              final image = n['image'] as String?;
              // Make news items dismissible for admin to provide a smooth delete interaction
              return Dismissible(
                key: Key('news_${n['id'] ?? idx}'),
                direction: _isAdmin ? DismissDirection.endToStart : DismissDirection.none,
                confirmDismiss: (dir) async {
                  if (!_isAdmin) return false;
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Delete news?'),
                      content: const Text('This will permanently delete the news item.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
                        ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await _onDeleteNews(n);
                    return true;
                  }
                  return false;
                },
                background: Container(
                  color: Colors.redAccent,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  leading: image != null
                      ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(image, width: 72, height: 56, fit: BoxFit.cover))
                      : const SizedBox(width: 72, height: 56),
                  title: Text(n['title'] ?? ''),
                  subtitle: Text(n['date'] ?? ''),
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(n['title'] ?? ''),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (image != null) Padding(padding: const EdgeInsets.only(bottom: 8.0), child: Image.network(image)),
                          Text(n['body'] ?? ''),
                        ],
                      ),
                      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
                    ),
                  ),
                  trailing: _isAdmin
                      ? Row(mainAxisSize: MainAxisSize.min, children: [IconButton(icon: const Icon(Icons.edit, size: 20), onPressed: () => _onEditNews(n))])
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _onEditNews(Map<String, dynamic> news) async {
    final id = news['id']?.toString();
    if (id == null) return;
    final titleCtrl = TextEditingController(text: news['title'] ?? '');
    final bodyCtrl = TextEditingController(text: news['body'] ?? '');
    final imageCtrl = TextEditingController(text: news['image'] ?? '');

    // Edit dialog returns action 'save' | 'delete' | 'cancel'
    final action = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit news'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: bodyCtrl, decoration: const InputDecoration(labelText: 'Body'), maxLines: 4),
          TextField(controller: imageCtrl, decoration: const InputDecoration(labelText: 'Image URL (optional)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop('cancel'), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop('delete'), child: const Text('Delete', style: TextStyle(color: Colors.red))),
          ElevatedButton(onPressed: () => Navigator.of(context).pop('save'), child: const Text('Save')),
        ],
      ),
    );

    if (action == 'delete') {
      await _onDeleteNews(news);
      return;
    }
    if (action != 'save') return;

    final payload = { 'title': titleCtrl.text.trim(), 'body': bodyCtrl.text.trim(), 'image': imageCtrl.text.trim() };
    try {
      final resp = await Api.put('/api/app/news/$id', payload, auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('News updated')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${resp.statusCode}')));
      }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update error: $e'))); }
  }

  Future<void> _onDeleteNews(Map<String, dynamic> news) async {
    final id = news['id']?.toString();
    if (id == null) return;
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Confirm delete'),
      content: const Text('Are you sure you want to delete this news item?'),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete'))],
    ));
    if (ok != true) return;
    try {
      final resp = await Api.delete('/api/app/news/$id', auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('News deleted')));
          setState(() { _future = _load(); });
        }
      } else {
        final msg = resp.body.isNotEmpty ? _tryExtractError(resp.body) : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $msg')));
      }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete error: $e'))); }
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
