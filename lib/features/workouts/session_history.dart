import 'package:flutter/material.dart';
import '../training/training_labels.dart';
import 'workout_session_page.dart';

typedef SessionHistoryLoader =
    Future<Map<String, dynamic>> Function(Map<String, String> query);

class SessionHistory extends StatefulWidget {
  const SessionHistory({super.key, required this.load});
  final SessionHistoryLoader load;
  @override
  State<SessionHistory> createState() => _SessionHistoryState();
}

class _SessionHistoryState extends State<SessionHistory> {
  final items = <Map<String, dynamic>>[];
  String? cursor, start, end;
  bool busy = false, failed = false, loaded = false;
  @override
  void initState() {
    super.initState();
    fetch();
  }

  Future<void> fetch({bool reset = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      if (reset) {
        items.clear();
        cursor = null;
      }
    });
    try {
      final value = await widget.load({
        'cursor': ?cursor,
        'start': ?start,
        'end': ?end,
      });
      if (!mounted) return;
      items.addAll((value['items'] as List).cast<Map<String, dynamic>>());
      cursor = value['cursor'];
      loaded = true;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Wrap(
            spacing: 12,
            children: [
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        final range = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );
                        if (range == null || !mounted) return;
                        start = range.start.toIso8601String().substring(0, 10);
                        end = range.end.toIso8601String().substring(0, 10);
                        await fetch(reset: true);
                      },
                icon: const Icon(Icons.date_range),
                label: Text(
                  start == null
                      ? s.text('Filter by date', 'تصفية بالتاريخ')
                      : '$start – $end',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () {
                        start = null;
                        end = null;
                        fetch(reset: true);
                      },
                child: Text(s.text('All dates', 'كل التواريخ')),
              ),
            ],
          );
        }
        if (index == items.length + 1) {
          return Column(
            children: [
              if (busy) const LinearProgressIndicator(),
              if (failed)
                TextButton(
                  onPressed: () => fetch(),
                  child: Text(s.text('Retry', 'إعادة المحاولة')),
                ),
              if (!busy && !failed && items.isEmpty)
                Text(
                  s.text('No workout history yet', 'لا يوجد سجل تمارين بعد'),
                ),
              if (cursor != null && !busy)
                TextButton(
                  onPressed: () => fetch(),
                  child: Text(s.text('Load more', 'تحميل المزيد')),
                ),
            ],
          );
        }
        final item = items[index - 1], date = item['date'] ?? '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (index == 1 || items[index - 2]['date'] != date)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  date,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            Card(
              child: ListTile(
                title: Text(
                  s.name(
                    item['programTitle'] ??
                        (s.ar ? item['titleAr'] : null) ??
                        item['title'],
                  ),
                ),
                subtitle: Text(
                  item['day'] == null
                      ? s.text('Previous workout', 'تمرين سابق')
                      : '${s.text('Day', 'اليوم')} ${item['day']} · ${item['summary']?['partial'] == true ? s.text('Partial', 'جزئي') : s.text('Completed', 'مكتمل')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SessionDetail(session: item),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class SessionDetail extends StatelessWidget {
  const SessionDetail({super.key, required this.session});
  final Map<String, dynamic> session;
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context), p = session['prescription'];
    return Scaffold(
      appBar: AppBar(title: Text(s.text('Workout history', 'سجل التمرين'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(session['date'] ?? ''),
          Text(s.name(session['programTitle'] ?? session['title'])),
          if (p != null) ...[
            Text(
              '${s.text('Program version', 'نسخة البرنامج')}: ${session['programRevision']} · ${s.text('Day', 'اليوم')} ${session['day']}',
            ),
            WorkoutSummary(session: session),
            for (var i = 0; i < (p['entries'] as List).length; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name(p['entries'][i]['name']),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (p['entries'][i]['equipmentId'] != null)
                        Text(
                          '${s.text('Equipment', 'الجهاز')}: ${p['entries'][i]['equipmentId']}',
                        ),
                      for (
                        var j = 0;
                        j <
                            (session['actual']['exercises'][i]['sets'] as List)
                                .length;
                        j++
                      )
                        Text(
                          '${s.text('Set', 'جولة')} ${j + 1} · ${s.text('Target', 'المطلوب')}: ${p['entries'][i]['targets'][j]['min']}–${p['entries'][i]['targets'][j]['max']} · ${session['actual']['exercises'][i]['sets'][j]['actualWeightKg'] ?? '—'} kg × ${session['actual']['exercises'][i]['sets'][j]['actualReps'] ?? '—'} · ${session['actual']['exercises'][i]['sets'][j]['completed'] == true ? s.text('Done', 'تم') : s.text('Not completed', 'غير مكتمل')}',
                        ),
                    ],
                  ),
                ),
              ),
            for (final group in p['groups'])
              ListTile(
                title: Text(s.label(group)),
                trailing: Icon(
                  session['actual']['groups'][group] == true
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
              ),
          ] else
            for (final entry in (session['logs'] as Map? ?? {}).entries)
              Card(
                child: ListTile(
                  title: Text(entry.key),
                  subtitle: Text(
                    (entry.value as List)
                        .map((r) => '${r['weightKg']} kg × ${r['reps']}')
                        .join(' · '),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
