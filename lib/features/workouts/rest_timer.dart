import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../training/training_labels.dart';

class RestClock {
  RestClock({this.seconds = 60, this.deadline});
  int seconds;
  DateTime? deadline;
  bool get running => deadline != null;
  int remaining(DateTime now) => deadline == null
      ? seconds
      : max(0, (deadline!.difference(now).inMilliseconds / 1000).ceil());
  void start(DateTime now) => deadline = now.add(Duration(seconds: seconds));
  void pause(DateTime now) {
    seconds = remaining(now);
    deadline = null;
  }

  void reset([int duration = 60]) {
    seconds = duration;
    deadline = null;
  }

  void adjust(int delta, DateTime now) {
    final next = (remaining(now) + delta).clamp(0, 600);
    seconds = next;
    if (running) deadline = now.add(Duration(seconds: next));
  }

  Map<String, dynamic> toJson() => {
    'seconds': seconds,
    'deadline': deadline?.toUtc().toIso8601String(),
  };
  factory RestClock.fromJson(Map data) => RestClock(
    seconds: data['seconds'] as int? ?? 60,
    deadline: DateTime.tryParse(data['deadline'] ?? ''),
  );
}

class RestTimerPanel extends StatefulWidget {
  const RestTimerPanel({
    super.key,
    required this.storageKey,
    required this.preferences,
  });
  final String storageKey;
  final SharedPreferences preferences;
  @override
  State<RestTimerPanel> createState() => RestTimerPanelState();
}

class RestTimerPanelState extends State<RestTimerPanel>
    with WidgetsBindingObserver {
  RestClock clock = RestClock();
  Timer? ticker;
  bool auto = false, alert = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final raw = widget.preferences.getString(widget.storageKey);
    if (raw != null) {
      final data = jsonDecode(raw) as Map;
      clock = RestClock.fromJson(data);
      auto = data['auto'] == true;
      alert = data['alert'] == true;
    }
    tick();
  }

  void save() {
    widget.preferences.setString(
      widget.storageKey,
      jsonEncode({...clock.toJson(), 'auto': auto, 'alert': alert}),
    );
  }

  void tick() {
    ticker?.cancel();
    if (!clock.running) return;
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (clock.remaining(DateTime.now()) == 0) {
        clock.reset(0);
        save();
        ticker?.cancel();
        if (alert) {
          SystemSound.play(SystemSoundType.alert);
          HapticFeedback.mediumImpact();
        }
      }
      setState(() {});
    });
  }

  void afterSet(int? seconds) {
    if (!auto) return;
    setState(() {
      clock.reset(seconds ?? 60);
      clock.start(DateTime.now());
      save();
      tick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      tick();
      setState(() {});
    } else {
      ticker?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    super.dispose();
  }

  void change(VoidCallback action) => setState(() {
    action();
    save();
    tick();
  });
  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context),
        remaining = clock.remaining(DateTime.now());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.text('Rest timer', 'مؤقت الراحة'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  onPressed: () => change(
                    () => clock.running
                        ? clock.pause(DateTime.now())
                        : clock.start(DateTime.now()),
                  ),
                  child: Text(
                    clock.running
                        ? s.text('Pause', 'إيقاف مؤقت')
                        : s.text('Start / Resume', 'بدء / متابعة'),
                  ),
                ),
                TextButton(
                  onPressed: () => change(() => clock.reset()),
                  child: Text(s.text('Reset', 'إعادة ضبط')),
                ),
                TextButton(
                  onPressed: () => change(() => clock.reset(0)),
                  child: Text(s.text('Skip', 'تخطي')),
                ),
                for (final delta in [-15, 15])
                  OutlinedButton(
                    onPressed: () =>
                        change(() => clock.adjust(delta, DateTime.now())),
                    child: Text(
                      '${delta > 0 ? '+' : ''}$delta ${s.text('sec', 'ثانية')}',
                    ),
                  ),
                for (final n in [30, 60, 90, 120])
                  ActionChip(
                    label: Text('$n ${s.text('sec', 'ثانية')}'),
                    onPressed: () => change(() => clock.reset(n)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.text('Auto-start after a set', 'بدء تلقائي بعد الجولة'),
              ),
              value: auto,
              onChanged: (v) => change(() => auto = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.text('Sound / vibration', 'صوت / اهتزاز')),
              subtitle: Text(
                s.text(
                  'Alerts while the app is active; remaining time survives backgrounding.',
                  'التنبيه أثناء نشاط التطبيق؛ يبقى الوقت صحيحاً في الخلفية.',
                ),
              ),
              value: alert,
              onChanged: (v) => change(() => alert = v),
            ),
          ],
        ),
      ),
    );
  }
}

class WorkoutElapsed extends StatefulWidget {
  const WorkoutElapsed({super.key, required this.startedAt});
  final String startedAt;
  @override
  State<WorkoutElapsed> createState() => _WorkoutElapsedState();
}

class _WorkoutElapsedState extends State<WorkoutElapsed>
    with WidgetsBindingObserver {
  Timer? ticker;
  void start() {
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      start();
    } else {
      ticker?.cancel();
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context),
        seconds = DateTime.now()
            .difference(DateTime.parse(widget.startedAt))
            .inSeconds;
    return Text(
      '${s.text('Elapsed', 'الوقت المنقضي')}: ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
    );
  }
}
