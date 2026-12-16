import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../theme/app_colors.dart';

class TeacherClassesScreen extends StatefulWidget {
  const TeacherClassesScreen({super.key});

  @override
  State<TeacherClassesScreen> createState() => _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends State<TeacherClassesScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await ApiClient.get('/api/teacher-profile/my-classes');
    final rows = data is Map ? data['classes'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Classes'), actions: [
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
      ]),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_outlined, size: 42),
                const SizedBox(height: 12),
                Text('Could not load assigned classes.\n${snapshot.error}', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Try again')),
              ]),
            ));
          }
          final classes = snapshot.data ?? [];
          if (classes.isEmpty) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.class_outlined, size: 54, color: AppColors.gray),
                SizedBox(height: 12),
                Text('No assigned classes yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text('Your assigned courses will appear here after the administrator assigns them.', textAlign: TextAlign.center),
              ]),
            ));
          }
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: classes.length,
              itemBuilder: (context, index) {
                final item = classes[index];
                final code = item['code']?.toString() ?? '';
                final title = item['title']?.toString() ?? 'Course';
                final role = item['role']?.toString().replaceAll('_', ' ') ?? '';
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withOpacity(.2),
                      child: const Icon(Icons.menu_book_outlined, color: AppColors.charcoal),
                    ),
                    title: Text('$code · $title', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${item['department_name'] ?? 'Department'}  •  Semester ${item['semester_no'] ?? '-'}\nBatch ${item['batch'] ?? '-'}  •  ${role.toUpperCase()}  •  Part ${item['final_part'] ?? '-'}'),
                    ),
                    isThreeLine: true,
                    trailing: Text('${item['credit'] ?? ''} Cr'),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
