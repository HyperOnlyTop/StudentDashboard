import 'dart:convert';
import 'package:flutter/material.dart';
import 'timetable_screen.dart';
import 'attendance_screen.dart';
import 'fees_screen.dart';
import '../l10n/app_localizations.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';
import 'admin_hub_screen.dart';
import 'score_view_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<List<dynamic>>? _newsFuture;
  int _studentCount = 0;
  int _courseCount = 0;
  int _newsCount = 0;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _newsFuture = _loadNews();
    _checkAdmin();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final sresp = await Api.get('/api/students');
      if (sresp.statusCode == 200) {
        final sdata = jsonDecode(sresp.body);
        if (sdata is List) _studentCount = sdata.length;
      }
    } catch (_) {}
    try {
      final cresp = await Api.get('/api/students/courses');
      if (cresp.statusCode == 200) {
        final cdata = jsonDecode(cresp.body);
        if (cdata is List) _courseCount = cdata.length;
      }
    } catch (_) {}
    try {
      final nresp = await Api.get('/api/app/news');
      if (nresp.statusCode == 200) {
        final ndata = jsonDecode(nresp.body);
        if (ndata is Map && ndata['news'] is List) _newsCount = (ndata['news'] as List).length;
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<List<dynamic>> _loadNews() async {
    try {
      final resp = await Api.get('/api/app/news');
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map && data['news'] is List) return data['news'] as List<dynamic>;
      }
    } catch (_) {}
    return [];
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

  Widget _buildTile(BuildContext context, IconData icon, String title, String subtitle, Widget destination) {
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => destination)),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 28, color: Colors.blue.shade700),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 8),
            Text(subtitle, style: TextStyle(color: Colors.grey.shade600, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildNewsList(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _newsFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        final list = snap.data ?? [];
        if (list.isEmpty) return const Center(child: Text('No announcements'));

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          itemCount: list.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (context, idx) {
            final n = list[idx] as Map<String, dynamic>;
            final image = n['image'] as String?;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              leading: image != null
                  ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(image, width: 88, height: 64, fit: BoxFit.cover))
                  : const SizedBox(width: 88, height: 64),
              title: Text(n['title'] ?? ''),
              subtitle: Text(n['date'] ?? ''),
              onTap: () => showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text(n['title'] ?? ''),
                  content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [if (image != null) Padding(padding: const EdgeInsets.only(bottom: 8.0), child: Image.network(image)), Text(n['body'] ?? '')]),
                  actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final viewInset = MediaQuery.of(context).viewInsets.bottom;
    final extraBottom = bottomPad + viewInset + 40.0;

    return AdminScaffold(
      title: AppLocalizations.of(context).t('home'),
      actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none))],
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(12.0, 12.0, 12.0, extraBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Blue gradient header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.blue.shade800, Colors.blue.shade600]),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(radius: 30, backgroundColor: Colors.white24, child: Icon(Icons.school, size: 34, color: Colors.white)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Student Management', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(AppLocalizations.of(context).t('welcome'), style: const TextStyle(color: Colors.white70)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Students', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('$_studentCount', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Stats cards
              Row(children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Courses', style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 6),
                      Text('$_courseCount', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Announcements', style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 6),
                      Text('$_newsCount', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(color: Colors.transparent),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('Quick Actions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    childAspectRatio: 1.05,
                    children: [
                      _buildTile(context, Icons.schedule, AppLocalizations.of(context).t('timetable'), AppLocalizations.of(context).t('view_schedule'), const TimetableScreen()),
                      _buildTile(context, Icons.check_circle, AppLocalizations.of(context).t('attendance'), AppLocalizations.of(context).t('mark_attendance'), const AttendanceScreen()),
                      _buildTile(context, Icons.payment, AppLocalizations.of(context).t('fees'), AppLocalizations.of(context).t('view_fees'), const FeesScreen()),
                      _buildTile(context, Icons.visibility, 'Xem điểm', 'Xem điểm các lớp', const ScoreViewScreen()),
                      if (_isAdmin) _buildTile(context, Icons.admin_panel_settings, 'Admin', 'Administration', const AdminHubScreen()),
                    ],
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(AppLocalizations.of(context).t('news'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 8),
              _buildNewsList(context),
              SizedBox(height: 8 + MediaQuery.of(context).padding.bottom),
            ],
          ),
        ),
      ),
    );
  }
}
