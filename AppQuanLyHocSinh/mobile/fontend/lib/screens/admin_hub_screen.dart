import 'package:flutter/material.dart';
import 'admin_users_screen.dart';
import 'admin_students_screen.dart';
import 'score_entry_screen.dart';
import 'score_view_screen.dart';
import '../widgets/admin_scaffold.dart';

class AdminHubScreen extends StatelessWidget {
  const AdminHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Admin',
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.person),
              label: const Text('Manage Users'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminUsersScreen())),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.school),
              label: const Text('Manage Students'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminStudentsScreen())),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.grade),
              label: const Text('Nhập điểm'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScoreEntryScreen())),
            ),
          ],
        ),
      ),
    );
  }
}
