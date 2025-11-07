import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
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
    } catch (_) {
      // ignore
    }
  }

  Future<void> _onCreatePressed() async {
    final dayCtrl = TextEditingController();
    final timeCtrl = TextEditingController();
    final subjectCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tạo thời khóa biểu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: dayCtrl, decoration: const InputDecoration(labelText: 'Day (e.g. Monday)')),
            TextField(controller: timeCtrl, decoration: const InputDecoration(labelText: 'Time (e.g. 08:00)')),
            TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Create')),
        ],
      ),
    );

    if (ok != true) return;
    final day = dayCtrl.text.trim();
    final time = timeCtrl.text.trim();
    final subject = subjectCtrl.text.trim();
    if (day.isEmpty || time.isEmpty || subject.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
      return;
    }

    final payload = {
      'day': day,
      'lessons': [ { 'time': time, 'subject': subject } ],
    };

    try {
      final resp = await Api.post('/api/app/timetable', payload, auth: true);
      if (resp.statusCode == 201 || resp.statusCode == 200) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Timetable created')));
        setState(() { _future = _load(); });
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create error: $e')));
    }
  }

  Future<List<dynamic>> _load() async {
    final resp = await Api.get('/api/app/timetable', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      return data['timetable'] as List<dynamic>;
    }
    throw Exception('Failed to load timetable: ${resp.statusCode}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _onCreatePressed,
              icon: const Icon(Icons.add),
              label: const Text('Tạo TKB'),
            )
          : null,
      // ensure content is not hidden behind the bottom navigation bar
      body: SafeArea(
        bottom: true,
        child: FutureBuilder<List<dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
            final list = snap.data ?? [];
            if (list.isEmpty) return const Center(child: Text('No timetable available'));
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(12, 12, 12, MediaQuery.of(context).padding.bottom + 20),
              itemCount: list.length,
              itemBuilder: (context, idx) {
                final day = list[idx];
                final lessons = (day['lessons'] as List<dynamic>?) ?? [];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(day['day'] ?? '', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                          Text(day['date'] ?? '', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          child: Column(
                            children: lessons.map<Widget>((l) {
                              final time = l['time'] ?? '';
                              final subject = l['subject'] ?? '';
                              final location = l['location'] ?? '';
                              final instructor = l['instructor'] ?? '';
                              final endTime = l['endTime'] ?? '';
                              // Each lesson is a Dismissible ListTile for clarity and smooth delete
                              return Dismissible(
                                key: Key('lesson_${l['id'] ?? l['time']}_${lessons.indexOf(l)}'),
                                direction: _isAdmin ? DismissDirection.endToStart : DismissDirection.none,
                                confirmDismiss: (dir) async {
                                  if (!_isAdmin) return false;
                                  final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
                                    title: const Text('Delete lesson?'),
                                    content: const Text('This will remove the lesson from timetable.'),
                                    actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete'))],
                                  ));
                                  if (ok == true) {
                                    await _onDeleteLesson(l);
                                    return true;
                                  }
                                  return false;
                                },
                                background: Container(color: Colors.redAccent, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
                                child: AnimatedSize(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                  child: Column(
                                    children: [
                                      ListTile(
                                        contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                        leading: Container(
                                          width: 72,
                                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                                          decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(time, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.indigo.shade700, fontWeight: FontWeight.w800)),
                                              if (endTime.isNotEmpty) Text(' - $endTime', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.indigo.shade600)),
                                            ],
                                          ),
                                        ),
                                        title: Text(subject, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (instructor.isNotEmpty) Text(instructor, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                                            if (location.isNotEmpty)
                                              Row(children: [const Icon(Icons.place, size: 12, color: Colors.grey), const SizedBox(width: 4), Text(location, style: TextStyle(color: Colors.grey.shade700, fontSize: 13))]),
                                          ],
                                        ),
                                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                          Chip(label: Text(l['type'] ?? 'Class'), backgroundColor: Colors.indigo.shade50),
                                          if (_isAdmin) const SizedBox(width: 8),
                                          if (_isAdmin)
                                            IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _onEditLesson(l), tooltip: 'Edit'),
                                        ]),
                                      ),
                                      if (lessons.indexOf(l) != lessons.length - 1) const Divider(height: 1),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _onEditLesson(Map<String, dynamic> lesson) async {
    final id = lesson['id']?.toString();
    if (id == null) return;
    final timeCtrl = TextEditingController(text: lesson['time'] ?? '');
    final endCtrl = TextEditingController(text: lesson['endTime'] ?? '');
    final subjectCtrl = TextEditingController(text: lesson['subject'] ?? '');
    final locationCtrl = TextEditingController(text: lesson['location'] ?? '');
    final instructorCtrl = TextEditingController(text: lesson['instructor'] ?? '');

    // Show dialog that returns an action: 'save' | 'delete' | 'cancel'
    final action = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit lesson'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: timeCtrl, decoration: const InputDecoration(labelText: 'Time (HH:mm)')),
            TextField(controller: endCtrl, decoration: const InputDecoration(labelText: 'End time (HH:mm)')),
            TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
            TextField(controller: instructorCtrl, decoration: const InputDecoration(labelText: 'Instructor (optional)')),
            TextField(controller: locationCtrl, decoration: const InputDecoration(labelText: 'Location (optional)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop('cancel'), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(context).pop('delete'),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(onPressed: () => Navigator.of(context).pop('save'), child: const Text('Save')),
        ],
      ),
    );

    if (action == 'delete') {
      await _onDeleteLesson(lesson);
      return;
    }
    if (action != 'save') return;

    final payload = {
      'time': timeCtrl.text.trim(),
      'endTime': endCtrl.text.trim(),
      'subject': subjectCtrl.text.trim(),
      'location': locationCtrl.text.trim(),
      'instructor': instructorCtrl.text.trim(),
    };
    try {
      final resp = await Api.put('/api/app/timetable/$id', payload, auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lesson updated')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${resp.statusCode}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update error: $e')));
    }
  }

  Future<void> _onDeleteLesson(Map<String, dynamic> lesson) async {
    final id = lesson['id']?.toString();
    if (id == null) return;
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Confirm delete'),
      content: const Text('Are you sure you want to delete this lesson?'),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete'))],
    ));
    if (ok != true) return;
    try {
      final resp = await Api.delete('/api/app/timetable/$id', auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lesson deleted')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: ${resp.statusCode}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete error: $e')));
    }
  }
}
