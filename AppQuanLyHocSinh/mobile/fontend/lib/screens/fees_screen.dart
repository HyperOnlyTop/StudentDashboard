import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../widgets/admin_scaffold.dart';

class FeesScreen extends StatefulWidget {
  const FeesScreen({super.key});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends State<FeesScreen> {
  Future<Map<String, dynamic>>? _future;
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

  Future<void> _createFee() async {
    // Enhanced create: select class, then select single student or all students in class
    try {
      final respStudents = await Api.get('/api/students', auth: true);
      if (respStudents.statusCode != 200) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load students: ${respStudents.statusCode}')));
        return;
      }
      final studentsJson = jsonDecode(respStudents.body) as List<dynamic>;
      // build classes list
      final classes = <String>{};
      for (final s in studentsJson) {
        final c = (s['Class'] ?? s['class'] ?? '').toString();
        if (c.isNotEmpty) classes.add(c);
      }
      final classList = classes.toList()..sort();

      String? selectedClass = classList.isNotEmpty ? classList[0] : null;
      bool applyToAll = true;
      String? selectedStudentId;
      final amountCtrl = TextEditingController();
      final dueCtrl = TextEditingController();
      final descCtrl = TextEditingController();

      final ok = await showDialog<bool>(context: context, builder: (context) {
        return StatefulBuilder(builder: (context, setSt) {
          // filter students for selected class
          final filtered = selectedClass == null ? <dynamic>[] : studentsJson.where((e) => ((e['Class'] ?? e['class'] ?? '')?.toString() ?? '') == selectedClass).toList();
          return AlertDialog(
            title: const Text('Create fee/invoice'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (classList.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  value: selectedClass,
                  items: classList.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setSt(() { selectedClass = v; selectedStudentId = null; }),
                  decoration: const InputDecoration(labelText: 'Class'),
                ),
                const SizedBox(height: 8),
              ],
              Row(children: [
                Expanded(child: RadioListTile<bool>(value: true, groupValue: applyToAll, title: const Text('All students'), onChanged: (v) => setSt(() => applyToAll = true))),
                Expanded(child: RadioListTile<bool>(value: false, groupValue: applyToAll, title: const Text('Single student'), onChanged: (v) => setSt(() => applyToAll = false))),
              ]),
              if (!applyToAll) ...[
                DropdownButtonFormField<String>(
                  value: selectedStudentId,
                  items: filtered.map((s) => DropdownMenuItem(value: s['Id']?.toString(), child: Text((s['FullName'] ?? s['fullName'] ?? s['StudentCode'] ?? s['studentCode'])?.toString() ?? ''))).toList(),
                  onChanged: (v) => setSt(() => selectedStudentId = v),
                  decoration: const InputDecoration(labelText: 'Student'),
                ),
                const SizedBox(height: 8),
              ],
              TextField(controller: amountCtrl, decoration: const InputDecoration(labelText: 'Amount')),
              TextField(controller: dueCtrl, decoration: const InputDecoration(labelText: 'Due date (YYYY-MM-DD)')),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
            ])),
            actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Create'))],
          );
        });
      });

      if (ok != true) return;

      final amount = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
      final due = dueCtrl.text.trim();
      final desc = descCtrl.text.trim();

      if (selectedClass == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No class selected')));
        return;
      }

      final targets = <String>[];
      if (applyToAll) {
        for (final s in studentsJson) {
          final c = (s['Class'] ?? s['class'] ?? '').toString();
          if (c == selectedClass) {
            final id = s['Id']?.toString();
            if (id != null && id.isNotEmpty) targets.add(id);
          }
        }
      } else {
        if (selectedStudentId == null || selectedStudentId!.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a student')));
          return;
        }
        targets.add(selectedStudentId!);
      }

      if (targets.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No students found for selected class')));
        return;
      }

      // create fees for each target sequentially and collect results
      int success = 0;
      final errors = <String>[];
      for (final tid in targets) {
        try {
          final payload = { 'studentId': tid, 'amountDue': amount, 'dueDate': due.isNotEmpty ? due : null, 'description': desc };
          final r = await Api.post('/api/app/fees', payload, auth: true);
          if (r.statusCode == 201) success++; else errors.add('Failed ${tid}: ${r.statusCode}');
        } catch (e) {
          errors.add('Error ${tid}: $e');
        }
      }

      if (mounted) {
        if (errors.isEmpty) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Created $success fees')));
        else ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Created $success fees; ${errors.length} errors')));
        setState(() { _future = _load(); });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Create error: $e')));
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final resp = await Api.get('/api/app/fees', auth: true);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      return data['fees'] as Map<String, dynamic>;
    }
    throw Exception('Failed to load fees: ${resp.statusCode}');
  }

  Future<void> _editFee(Map<String, dynamic> inv) async {
    final id = inv['id']?.toString();
    if (id == null || id.isEmpty) return;
    final sidCtrl = TextEditingController(text: inv['studentId']?.toString() ?? '');
    final amtCtrl = TextEditingController(text: inv['amount']?.toString() ?? (inv['amountDue']?.toString() ?? ''));
    final dueCtrl = TextEditingController(text: inv['dueDate']?.toString() ?? inv['paidDate']?.toString() ?? '');
    final descCtrl = TextEditingController(text: inv['description']?.toString() ?? '');
    final statusCtrl = TextEditingController(text: inv['status']?.toString() ?? '');

    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Edit fee/invoice'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: sidCtrl, decoration: const InputDecoration(labelText: 'StudentId (GUID)')),
        TextField(controller: amtCtrl, decoration: const InputDecoration(labelText: 'Amount')),
        TextField(controller: dueCtrl, decoration: const InputDecoration(labelText: 'Due date (YYYY-MM-DD)')),
        TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
        TextField(controller: statusCtrl, decoration: const InputDecoration(labelText: 'Status')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Save'))],
    ));
    if (ok != true) return;
    final payload = {
      'studentId': sidCtrl.text.trim(),
      'amountDue': double.tryParse(amtCtrl.text.trim()) ?? 0,
      'dueDate': dueCtrl.text.trim(),
      'description': descCtrl.text.trim(),
      'status': statusCtrl.text.trim()
    };
    try {
      final resp = await Api.put('/api/app/fees/$id', payload, auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fee updated')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${resp.statusCode}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update error: $e')));
    }
  }

  Future<void> _deleteFee(String id) async {
    final sure = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Confirm delete'),
      content: const Text('Are you sure you want to delete this fee/invoice?'),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete'))],
    ));
    if (sure != true) return;
    try {
      final resp = await Api.delete('/api/app/fees/$id', auth: true);
      if (resp.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fee deleted')));
          setState(() { _future = _load(); });
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: ${resp.statusCode}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Fees',
      floatingActionButton: _isAdmin ? FloatingActionButton.extended(onPressed: _createFee, icon: const Icon(Icons.add), label: const Text('Tạo')) : null,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          final data = snap.data!;
          final invoices = List<dynamic>.from(data['invoices'] ?? []);
          final currency = data['currency']?.toString() ?? '';
          final balance = data['balance'] != null ? data['balance'].toString() : '';
          final dueDate = data['dueDate']?.toString() ?? '';

          return Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (currency.isNotEmpty || balance.isNotEmpty) ...[
                Text('Balance: ${currency.isNotEmpty ? currency : ''} ${balance.isNotEmpty ? balance : ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (dueDate.isNotEmpty) Text('Due date: $dueDate'),
                const SizedBox(height: 12),
              ],
              const Text('Invoices', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (invoices.isEmpty) ...[
                const Padding(padding: EdgeInsets.only(top:12.0), child: Text('No invoices'))
              ] else ...invoices.map((inv) {
                final id = inv['id']?.toString() ?? '';
                final amount = (inv['amount'] ?? inv['amountDue'] ?? 0).toString();
                bool isPaid = false;
                try {
                  if (inv['paid'] is bool) isPaid = inv['paid'];
                  else if (inv['status'] != null) isPaid = inv['status'].toString().toLowerCase() == 'paid';
                  else {
                    final paidAmt = inv['paidAmount'] ?? inv['amountPaid'];
                    final amtNum = double.tryParse((inv['amount'] ?? inv['amountDue'] ?? 0).toString()) ?? 0.0;
                    final paidNum = double.tryParse((paidAmt ?? '0').toString()) ?? 0.0;
                    isPaid = paidNum >= amtNum && amtNum > 0;
                  }
                } catch (e) { isPaid = false; }

                return ListTile(
                  title: Text(id),
                  subtitle: Text('$amount - ${isPaid ? 'Paid' : 'Unpaid'}'),
                  trailing: _isAdmin
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _editFee(inv),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _deleteFee(id),
                          ),
                        ])
                      : null,
                );
              }).toList(),
            ]),
          );
        },
      ),
    );
  }
}
