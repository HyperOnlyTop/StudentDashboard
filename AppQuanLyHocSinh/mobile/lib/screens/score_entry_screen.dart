import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class ScoreEntryScreen extends StatefulWidget {
  const ScoreEntryScreen({super.key});

  @override
  State<ScoreEntryScreen> createState() => _ScoreEntryScreenState();
}

class _ScoreEntryScreenState extends State<ScoreEntryScreen> {
  List<String> classes = [];
  String? selectedClass;
  List<Map<String, dynamic>> courses = [];
  String? selectedCourseId;
  List<Map<String, dynamic>> students = [];
  bool loading = false;
  bool isAdmin = false;
  final Map<String, TextEditingController> _scoreControllers = {};

  @override
  void initState() {
    super.initState();
    _initPage();
  }

  Future<void> _initPage() async {
    setState(() => loading = true);
    // determine role
    final me = await Api.getMe();
    String? role;
    if (me != null) {
      // response shape: { user: { id, email, role }, student }
      if (me['user'] != null && me['user'] is Map && me['user']['role'] != null) {
        role = me['user']['role'].toString().toLowerCase();
      } else if (me['role'] != null) {
        role = me['role'].toString().toLowerCase();
      }
    }
    setState(() {
      isAdmin = role == 'admin';
    });
    await _fetchClassesAndCourses();
    setState(() => loading = false);
  }

  Future<void> _fetchClassesAndCourses() async {
    setState(() => loading = true);
    final classData = await Api.getClasses();
    final courseData = await Api.getCourses();
    setState(() {
      classes = classData;
      courses = courseData;
      // reset lựa chọn khi reload
      selectedClass = null;
      selectedCourseId = null;
      students = [];
      loading = false;
    });
  }

  Future<void> _fetchStudents() async {
    if (selectedClass == null || selectedCourseId == null) return;
    setState(() => loading = true);
    final data = await Api.getStudentsByClass(selectedClass!);
    // initialize controllers for each student
    for (final s in data) {
      final id = (s['id'] ?? s['Id'] ?? s['Id']?.toString() ?? '').toString();
      if (id.isEmpty) continue;
      final existing = _scoreControllers[id];
      final scoreText = (s['score'] != null) ? s['score'].toString() : '';
      if (existing == null) {
        _scoreControllers[id] = TextEditingController(text: scoreText);
      } else {
        existing.text = scoreText;
      }
    }
    setState(() {
      students = data;
      loading = false;
    });
  }

  @override
  void dispose() {
    for (final c in _scoreControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveScores() async {
    if (selectedCourseId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng chọn môn học trước khi lưu')));
      return;
    }
    // iterate over students and save any scores (simple implementation: save all non-empty)
    if (!isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bạn không có quyền lưu điểm')));
      return;
    }

    var anyError = false;
    for (final s in students) {
      final id = (s['id'] ?? s['Id'] ?? '').toString();
      if (id.isEmpty) continue;
      final ctrl = _scoreControllers[id];
      if (ctrl == null) continue;
      final txt = ctrl.text.trim();
      try {
        if (txt.isEmpty) {
          // clear score
          final updated = await Api.patchStudentScore(id, null);
          // update local student in list
          final idx = students.indexWhere((x) => ((x['id'] ?? x['Id'] ?? '').toString()) == id);
          if (idx != -1) {
            if (updated != null) {
              students[idx]['score'] = updated['Score'] ?? updated['score'] ?? null;
            } else {
              students[idx]['score'] = null;
            }
          }
        } else {
          final parsed = double.tryParse(txt);
          if (parsed == null) continue;
          final updated = await Api.patchStudentScore(id, parsed);
          final idx = students.indexWhere((x) => ((x['id'] ?? x['Id'] ?? '').toString()) == id);
          if (idx != -1) {
            if (updated != null) {
              students[idx]['score'] = updated['Score'] ?? updated['score'] ?? parsed;
              // reflect any normalized formatting from server
              _scoreControllers[id]?.text = (students[idx]['score'] != null) ? students[idx]['score'].toString() : '';
            } else {
              students[idx]['score'] = parsed;
            }
          }
        }
      } catch (e) {
        anyError = true;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(anyError ? 'Hoàn tất (một số lỗi)' : 'Scores saved')));
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Nhập điểm',
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _saveScores,
              icon: const Icon(Icons.save),
              label: const Text('Lưu điểm'),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButton<String>(
                    value: selectedClass,
                    hint: const Text('Chọn lớp'),
                    items: classes.isNotEmpty
                        ? classes.map((c) => DropdownMenuItem<String>(value: c, child: Text(c))).toList()
                        : [const DropdownMenuItem<String>(value: null, child: Text('Không có lớp'))],
                    onChanged: classes.isNotEmpty
                        ? (val) {
                            setState(() => selectedClass = val);
                            _fetchStudents();
                          }
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButton<String>(
                    value: selectedCourseId,
                    hint: const Text('Chọn môn học'),
                    items: courses.isNotEmpty
                        ? courses.map((c) => DropdownMenuItem<String>(
                              value: c['Id']?.toString() ?? '',
                              child: Text(c['CourseName'] ?? ''),
                            )).toList()
                        : [const DropdownMenuItem<String>(value: null, child: Text('Không có môn học'))],
                    onChanged: courses.isNotEmpty
                        ? (val) {
                            setState(() => selectedCourseId = val);
                            _fetchStudents();
                          }
                        : null,
                  ),
                  const SizedBox(height: 16),
                  if (students.isNotEmpty)
                    Expanded(
                      child: ListView.builder(
                        itemCount: students.length,
                        itemBuilder: (context, idx) {
                          final s = students[idx];
                          final sid = (s['id'] ?? s['Id'] ?? '').toString();
                          return ListTile(
                            title: Text(s['name'] ?? ''),
                            subtitle: Text('Mã SV: ${s['code'] ?? ''}'),
                            trailing: SizedBox(
                              width: 200,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _scoreControllers[sid],
                                      decoration: const InputDecoration(
                                        labelText: 'Điểm',
                                      ),
                                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                                    ),
                                  ),
                                  if (isAdmin) ...[
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                                      onPressed: () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (_) => AlertDialog(
                                            title: const Text('Xóa điểm'),
                                            content: const Text('Bạn có chắc muốn xóa điểm của học sinh này?'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          try {
                                            final ok2 = await Api.deleteStudentScore(sid);
                                            if (ok2) {
                                              _scoreControllers[sid]?.text = '';
                                              final idx = students.indexWhere((x) => ((x['id'] ?? x['Id'] ?? '').toString()) == sid);
                                              if (idx != -1) students[idx]['score'] = null;
                                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa điểm')));
                                            } else {
                                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xóa thất bại')));
                                            }
                                          } catch (e) {
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lỗi khi xóa')));
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
