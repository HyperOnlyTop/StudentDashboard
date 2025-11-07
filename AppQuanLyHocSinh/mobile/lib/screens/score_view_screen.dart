import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class ScoreViewScreen extends StatefulWidget {
  const ScoreViewScreen({super.key});

  @override
  State<ScoreViewScreen> createState() => _ScoreViewScreenState();
}

class _ScoreViewScreenState extends State<ScoreViewScreen> {
  List<String> classes = [];
  String? selectedClass;
  List<Map<String, dynamic>> students = [];
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  Future<void> _fetchClasses() async {
    setState(() => loading = true);
    final data = await Api.getClasses();
    setState(() {
      classes = data;
      loading = false;
    });
  }

  Future<void> _fetchStudents(String className) async {
    setState(() => loading = true);
    final data = await Api.getStudentsByClass(className);
    setState(() {
      students = data;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Xem điểm',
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
                    items: classes
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) {
                      setState(() => selectedClass = val);
                      if (val != null) _fetchStudents(val);
                    },
                  ),
                  const SizedBox(height: 16),
                  if (students.isNotEmpty)
                    Expanded(
                      child: ListView.builder(
                        itemCount: students.length,
                        itemBuilder: (context, idx) {
                          final s = students[idx];
                          return ListTile(
                            title: Text(s['name'] ?? ''),
                            subtitle: Text('Mã SV: ${s['code'] ?? ''}'),
                            // Hiển thị điểm nếu có
                            trailing: Text(s['score']?.toString() ?? '-'),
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
