import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../training/training_labels.dart';
import '../workouts/session_history.dart';

class TrainerMemberProgress extends ConsumerStatefulWidget {
  const TrainerMemberProgress({super.key, required this.member});
  final Map<String, dynamic> member;
  @override
  ConsumerState<TrainerMemberProgress> createState() =>
      _TrainerMemberProgressState();
}

class _TrainerMemberProgressState extends ConsumerState<TrainerMemberProgress> {
  late Future<Map<String, dynamic>> summary;
  String get path => 'workflow/members/${widget.member['uid']}';
  Future<Map<String, dynamic>> load() => ref
      .read(adminApiServiceProvider)
      .trainingRequest('GET', '$path/progress');
  @override
  void initState() {
    super.initState();
    summary = load();
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.member['fullName']),
          bottom: TabBar(
            tabs: [
              Tab(text: s.text('Progress', 'التقدم')),
              Tab(text: s.text('History', 'السجل')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: summary,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () => setState(() => summary = load()),
                      child: Text(s.text('Retry', 'إعادة المحاولة')),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final data = snapshot.data!, calendar = data['calendar'] as Map;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      s.text(
                        'Read-only workout progress',
                        'تقدم التمارين — للقراءة فقط',
                      ),
                    ),
                    ListTile(
                      title: Text(
                        s.text('Finished sessions', 'الجلسات المنتهية'),
                      ),
                      trailing: Text('${data['finished']}'),
                    ),
                    ListTile(
                      title: Text(s.text('Consistency', 'الانتظام')),
                      trailing: Text(
                        calendar['consistency'] == null
                            ? '—'
                            : '${calendar['consistency']}%',
                      ),
                    ),
                    ListTile(
                      title: Text(
                        s.text('Training streak', 'أيام التدريب المتتالية'),
                      ),
                      trailing: Text('${calendar['streak']}'),
                    ),
                    ListTile(
                      title: Text(
                        s.text('Personal records', 'الأرقام الشخصية'),
                      ),
                      trailing: Text('${data['personalRecordCount']}'),
                    ),
                    if (data['program'] != null)
                      ListTile(
                        title: Text(s.name(data['program']['title'])),
                        subtitle: Text(
                          '${calendar['completedDates']}/${calendar['scheduled']} ${s.text('training days', 'أيام تدريب')}',
                        ),
                      ),
                  ],
                );
              },
            ),
            SessionHistory(
              load: (query) => ref
                  .read(adminApiServiceProvider)
                  .trainingRequest('GET', '$path/history', query: query),
            ),
          ],
        ),
      ),
    );
  }
}
