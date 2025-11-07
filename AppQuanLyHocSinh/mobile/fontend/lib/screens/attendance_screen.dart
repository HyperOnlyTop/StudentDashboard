import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../widgets/admin_scaffold.dart';
import '../services/api.dart';
import 'package:permission_handler/permission_handler.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  Future<Map<String, dynamic>>? _future;
  String _generatedCode = '';
  bool _submitting = false;
  bool _isStudent = false;
  Future<List<Map<String, dynamic>>>? _timetableFuture;
  // lessons are loaded per-request; keep in timetable future result
  Map<String, dynamic>? _selectedLesson;
  // server-provided expiry (unused in UI currently)
  List<Map<String, dynamic>> _checkins = [];
  Timer? _checkinsTimer;

  // PIN entry controllers for student UI
  final List<TextEditingController> _pinCtrls = List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _pinFocus = List.generate(4, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    _future = _load();
    _timetableFuture = _loadTimetable();
    _generateCode();
    _checkRole();
  }

  Future<List<Map<String, dynamic>>> _loadTimetable() async {
    final resp = await Api.get('/api/app/timetable', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      final tt = data['timetable'] as List<dynamic>? ?? [];
      final List<Map<String, dynamic>> items = [];
      for (final day in tt) {
        final dayName = day['day'] ?? '';
        final lessons = (day['lessons'] as List<dynamic>?) ?? [];
        for (final l in lessons) {
          items.add({
            'id': l['id'],
            'label': '${l['subject']} - ${l['location'] ?? ''} (${dayName} ${l['time'] ?? ''})',
            'subject': l['subject'],
            'location': l['location'],
            'time': l['time']
          });
        }
      }
      return items;
    }
    return [];
  }

  Future<void> _checkRole() async {
    try {
      final resp = await Api.get('/api/auth/me', auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final parsed = jsonDecode(resp.body);
        final user = parsed['user'];
        if (user != null) {
          final role = (user['role'] ?? user['Role'] ?? '').toString().toLowerCase();
          if (mounted) {
            setState(() => _isStudent = role == 'student');
            if (_isStudent) {
              // focus first digit
              Future.delayed(Duration.zero, () => FocusScope.of(context).requestFocus(_pinFocus[0]));
            }
          }
        }
      }
    } catch (_) {}
  }

  void _generateCode() {
    final rnd = DateTime.now().millisecondsSinceEpoch % 9000;
    final v = (1000 + rnd).toString().padLeft(4, '0');
    _generatedCode = v.substring(v.length - 4);
  }

  Future<Map<String, dynamic>> _load() async {
    final resp = await Api.get('/api/app/attendance', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      final attendance = data['attendance'] as Map<String, dynamic>?;
      if (attendance != null) {
        return attendance;
      }
    }
    // Return empty data structure instead of throwing
    return {'presentToday': false, 'monthPercent': 0, 'recent': []};
  }

  Future<void> _submitAttendance() async {
    setState(() => _submitting = true);
    try {
      final resp = await Api.post('/api/app/attendance', {'code': _generatedCode}, auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Attendance submitted')));
          setState(() { _future = _load(); });
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Submit failed: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String get _enteredPin => _pinCtrls.map((c) => c.text).join();

  Future<void> _submitPin() async {
    final code = _enteredPin;
    if (code.length != 4) return;
    setState(() => _submitting = true);
    try {
      final resp = await Api.post('/api/app/attendance', {'code': code}, auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Điểm danh thành công')));
          // refresh
          setState(() { _future = _load(); });
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $msg')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _createServerCode() async {
    if (_selectedLesson == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng chọn tiết/ môn trước')));
      return;
    }
    setState(() => _submitting = true);
    try {
      final resp = await Api.post('/api/app/attendance/code', {'timetableEntryId': _selectedLesson!['id'], 'ttlMinutes': 1}, auth: true).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final b = jsonDecode(resp.body);
        setState(() {
          _generatedCode = b['code'] ?? '';
        });
        // start polling checkins
        _startCheckinsPolling();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mã tạo thành công (1 phút)')));
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tạo mã thất bại: $msg')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi tạo mã: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _startCheckinsPolling() {
    // cancel existing
    _checkinsTimer?.cancel();
    _fetchCheckins();
    _checkinsTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchCheckins());
  }

  Future<void> _fetchCheckins() async {
    try {
      final resp = await Api.get('/api/app/attendance/code/checkins', auth: true).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final body = jsonDecode(resp.body);
        final list = (body['checkins'] as List<dynamic>?) ?? [];
        if (mounted) setState(() { _checkins = List<Map<String,dynamic>>.from(list.map((e) => e as Map<String,dynamic>)); });
      }
    } catch (_) {}
  }

  Future<void> _exportToExcel() async {
    if (_checkins.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không có dữ liệu để xuất'))
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final resp = await Api.get('/api/app/attendance/code/export', auth: true).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        // On mobile, file will be downloaded by browser or need file_picker package
        // For now, show success and guide user
        if (!kIsWeb && Platform.isAndroid) {
          // Request storage permission
          final status = await Permission.storage.request();
          if (status.isGranted || await Permission.manageExternalStorage.request().isGranted) {
            // Save to Downloads folder
            final directory = Directory('/storage/emulated/0/Download');
            if (await directory.exists()) {
              final filename = 'diem_danh_${_generatedCode}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
              final file = File('${directory.path}/$filename');
              await file.writeAsBytes(resp.bodyBytes);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('File đã lưu vào Downloads/$filename'))
                );
              }
              return;
            }
          }
        }
        
        // Fallback: show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File Excel đã được tạo thành công. Vui lòng kiểm tra thư mục Downloads.'))
          );
        }
      } else {
        final msg = resp.body.isNotEmpty ? resp.body : 'Status ${resp.statusCode}';
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Xuất file thất bại: $msg'))
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xuất file: $e'))
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Attendance',
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('Không thể tải dữ liệu điểm danh'));
          final data = snap.data!;
          final recent = (data['recent'] as List<dynamic>?) ?? [];
          
          // Check if data is empty/default
          final hasData = data['presentToday'] != false || data['monthPercent'] != 0 || recent.isNotEmpty;
          
          return Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (hasData) ...[
                Text('Present today: ${data['presentToday'] ? 'Yes' : 'No'}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Text('Month attendance: ${data['monthPercent']}%', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
              ],
              // Student-style attendance entry UI
              if (_isStudent)
                Center(
                  child: Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 6,
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.9,
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Điểm danh', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text('Mã điểm danh sẽ được giảng viên cung cấp trong quá trình điểm danh', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
                        const SizedBox(height: 20),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(4, (i) {
                          return SizedBox(
                            width: 56,
                            child: TextField(
                              controller: _pinCtrls[i],
                              focusNode: _pinFocus[i],
                              autofocus: i == 0,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                              keyboardType: TextInputType.number,
                              maxLength: 1,
                              decoration: InputDecoration(counterText: '', enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),),
                              onChanged: (v) {
                                if (v.isNotEmpty) {
                                  if (i < 3) FocusScope.of(context).requestFocus(_pinFocus[i + 1]);
                                  else FocusScope.of(context).unfocus();
                                } else {
                                  if (i > 0) FocusScope.of(context).requestFocus(_pinFocus[i - 1]);
                                }
                                setState(() {});
                              },
                            ),
                          );
                        })),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _enteredPin.length == 4 && !_submitting ? _submitPin : null,
                            child: _submitting ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Text('Xác nhận'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Thoát')),
                      ]),
                    ),
                  ),
                )
              else
                // Non-student view (teacher/admin) - existing generated code card
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Check-in', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      // Use a LayoutBuilder to switch to a vertical layout on narrow widths
                      LayoutBuilder(builder: (context, constraints) {
                        final narrow = constraints.maxWidth < 360;
                        if (narrow) {
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Code', style: TextStyle(color: Colors.grey.shade700)),
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160, minWidth: 48),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal:12, vertical:8),
                                decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8)),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: Text(_generatedCode, style: const TextStyle(fontSize: 18, letterSpacing: 4, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ),
                          ]);
                        }
                        // Wider layout: label + code on the same row
                        return Row(children: [
                          Expanded(child: Text('Code', style: TextStyle(color: Colors.grey.shade700))),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160, minWidth: 48),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal:12, vertical:8),
                              decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8)),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: Text(_generatedCode, style: const TextStyle(fontSize: 18, letterSpacing: 4, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ),
                        ]);
                      }),
                      const SizedBox(height: 12),
                      // teacher: select lesson
                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: _timetableFuture,
                        builder: (context, tsnap) {
                          if (tsnap.connectionState != ConnectionState.done) return const SizedBox();
                          final lessons = tsnap.data ?? [];
                          return Column(children: [
                            if (lessons.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom:8.0),
                                child: DropdownButtonFormField<dynamic>(
                                  decoration: const InputDecoration(labelText: 'Chọn tiết/ môn'),
                                  value: _selectedLesson != null ? _selectedLesson!['id'] : null,
                                  items: lessons.map((l) => DropdownMenuItem(value: l['id'], child: Text(l['label'] ?? ''))).toList(),
                                  onChanged: (v) {
                                    final sel = lessons.cast<Map<String,dynamic>>().firstWhere((e) => e['id'] == v, orElse: () => <String,dynamic>{});
                                    setState(() { _selectedLesson = sel.isNotEmpty ? sel : null; });
                                  },
                                ),
                              ),
                            Row(children: [
                              ElevatedButton.icon(onPressed: _submitting ? null : () => _submitAttendance(), icon: const Icon(Icons.check), label: _submitting ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Text('Submit')),
                              const SizedBox(width: 12),
                              TextButton(onPressed: _createServerCode, child: const Text('Tạo mã (1 phút)'))
                            ]),
                            const SizedBox(height: 12),
                            // checkins list for teacher
                            if (_checkins.isNotEmpty)
                              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Danh sách đã điểm danh', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ElevatedButton.icon(
                                      onPressed: _submitting ? null : _exportToExcel,
                                      icon: const Icon(Icons.download, size: 18),
                                      label: const Text('Xuất Excel'),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ..._checkins.map((c) {
                                  final s = c['student'] ?? {};
                                  final name = s['fullName'] ?? '';
                                  final code = s['studentCode'] ?? '';
                                  final loc = c['location'] ?? '';
                                  return ListTile(title: Text('$name'), subtitle: Text('Mã: $code${loc != null && loc.toString().isNotEmpty ? ' • Vị trí: $loc' : ''}'));
                                }).toList()
                              ])
                          ]);
                        },
                      ),
                    ]),
                  ),
                ),
              const SizedBox(height: 12),
              if (recent.isNotEmpty) ...[
                const Text('Recent records', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...recent.map((r) => ListTile(title: Text(r['date']), trailing: Text(r['status']))).toList(),
              ] else if (!_isStudent && hasData) ...[
                const Text('Recent records', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Chưa có bản ghi điểm danh nào', style: TextStyle(color: Colors.grey)),
              ],
            ]),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final c in _pinCtrls) {
      c.dispose();
    }
    for (final f in _pinFocus) {
      f.dispose();
    }
    _checkinsTimer?.cancel();
    super.dispose();
  }
}
