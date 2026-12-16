import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import '../authentication/data/member_auth_api.dart';
import '../training/training_labels.dart';
import 'assigned_program_view.dart';

final workoutInboxProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, uid) async {
      if (ref.watch(authStateProvider).value?.uid != uid) {
        return {'items': [], 'unread': 0};
      }
      return ref.watch(memberAuthApiProvider).workoutNotifications();
    });
bool acceptsWorkoutPush(Map<String, dynamic> data, String? uid) =>
    uid != null &&
    data['ownerUid'] == uid &&
    data['kind'] == 'workout_assigned' &&
    data['programId'] is String &&
    RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(data['programId']);

class WorkoutPushRegistration {
  static bool get supported =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty;
  static String? token;
  static bool detaching = false;
  static Future<bool> enable(
    MemberAuthApi api,
    String locale, {
    bool ask = false,
  }) async {
    if (!supported || detaching) return false;
    final push = FirebaseMessaging.instance;
    return registerIfPermitted(
      api,
      locale,
      permission: () async =>
          (ask
                  ? await push.requestPermission()
                  : await push.getNotificationSettings())
              .authorizationStatus ==
          AuthorizationStatus.authorized,
      tokenSource: push.getToken,
    );
  }

  static Future<bool> registerIfPermitted(
    MemberAuthApi api,
    String locale, {
    required Future<bool> Function() permission,
    required Future<String?> Function() tokenSource,
  }) async {
    if (detaching || !await permission()) return false;
    final value = await tokenSource();
    if (value == null || detaching) return false;
    final previous = token;
    token = value;
    await api.registerNotificationDevice(value, locale);
    if (previous != null && previous != value) {
      try {
        await api.removeNotificationDevice(previous);
      } catch (_) {}
    }
    return true;
  }

  static Future<void> detach(MemberAuthApi api) async {
    if (!supported) return;
    detaching = true;
    final previous = token;
    if (previous == null) return;
    bool unbound = false;
    try {
      await api.removeNotificationDevice(previous);
      unbound = true;
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken();
      token = null;
    } catch (_) {
      if (!unbound) rethrow;
      token = null;
    }
  }
}

Future<void> openAssignedProgram(
  BuildContext context,
  MemberAuthApi api,
  String id,
) async {
  final s = TrainingLabels(context);
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => _AssignedNoticePage(
        api: api,
        id: id,
        title: s.text('Workout program', 'برنامج التمارين'),
      ),
    ),
  );
}

class _AssignedNoticePage extends StatefulWidget {
  const _AssignedNoticePage({
    required this.api,
    required this.id,
    required this.title,
  });
  final MemberAuthApi api;
  final String id, title;
  @override
  State<_AssignedNoticePage> createState() => _AssignedNoticePageState();
}

class _AssignedNoticePageState extends State<_AssignedNoticePage> {
  late Future<Map<String, dynamic>> data;
  @override
  void initState() {
    super.initState();
    data = widget.api.assignedProgram(widget.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (c, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () =>
                  setState(() => data = widget.api.assignedProgram(widget.id)),
              child: Text(
                TrainingLabels(
                  c,
                ).text('Could not load. Retry', 'تعذر التحميل. أعد المحاولة'),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: AssignedProgramView(
            program: Map<String, dynamic>.from(snapshot.data!['program']),
          ),
        );
      },
    ),
  );
}

class WorkoutNotificationSession extends ConsumerStatefulWidget {
  const WorkoutNotificationSession({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<WorkoutNotificationSession> createState() =>
      _WorkoutNotificationSessionState();
}

class _WorkoutNotificationSessionState
    extends ConsumerState<WorkoutNotificationSession>
    with WidgetsBindingObserver {
  StreamSubscription? foreground, opened, refresh;
  String? uid;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) start();
    });
  }

  Future<void> start() async {
    uid = ref.read(authStateProvider).value?.uid;
    if (!WorkoutPushRegistration.supported) return;
    WorkoutPushRegistration.detaching = false;
    foreground = FirebaseMessaging.onMessage.listen((m) {
      if (acceptsWorkoutPush(m.data, uid) && mounted) {
        ref.invalidate(workoutInboxProvider(uid!));
      }
    });
    opened = FirebaseMessaging.onMessageOpenedApp.listen((m) => open(m));
    refresh = FirebaseMessaging.instance.onTokenRefresh.listen((_) {
      register();
    });
    await register();
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) open(initial);
    } catch (_) {}
  }

  Future<void> register() async {
    if (!mounted || uid != ref.read(authStateProvider).value?.uid) return;
    try {
      await WorkoutPushRegistration.enable(
        ref.read(memberAuthApiProvider),
        Localizations.localeOf(context).languageCode,
      );
    } catch (_) {}
  }

  void open(RemoteMessage message) {
    if (!mounted ||
        uid != ref.read(authStateProvider).value?.uid ||
        !acceptsWorkoutPush(message.data, uid)) {
      return;
    }
    ref.invalidate(workoutInboxProvider(uid!));
    openAssignedProgram(
      context,
      ref.read(memberAuthApiProvider),
      message.data['programId'],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && uid != null) {
      ref.invalidate(workoutInboxProvider(uid!));
      register();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    foreground?.cancel();
    opened?.cancel();
    refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class WorkoutInboxButton extends ConsumerWidget {
  const WorkoutInboxButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    if (uid == null) return const SizedBox.shrink();
    final unread =
        ref.watch(workoutInboxProvider(uid)).value?['unread'] as int? ?? 0;
    return IconButton(
      tooltip: TrainingLabels(
        context,
      ).text('Workout notifications', 'إشعارات التمارين'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const WorkoutInboxPage()),
      ),
    );
  }
}

class WorkoutInboxPage extends ConsumerStatefulWidget {
  const WorkoutInboxPage({super.key});
  @override
  ConsumerState<WorkoutInboxPage> createState() => _WorkoutInboxPageState();
}

class _WorkoutInboxPageState extends ConsumerState<WorkoutInboxPage> {
  final items = <Map<String, dynamic>>[];
  String? cursor, error;
  bool loading = false;
  int unread = 0;
  @override
  void initState() {
    super.initState();
    load(true);
  }

  Future<void> load(bool reset) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ref
          .read(memberAuthApiProvider)
          .workoutNotifications(cursor: reset ? null : cursor);
      if (!mounted) return;
      setState(() {
        if (reset) items.clear();
        items.addAll((result['items'] as List).cast<Map<String, dynamic>>());
        cursor = result['nextCursor'];
        unread = result['unread'];
      });
    } catch (_) {
      if (mounted) setState(() => error = 'failed');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainingLabels(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.text('Workout notifications', 'إشعارات التمارين')),
        actions: [
          IconButton(
            onPressed: () => load(true),
            tooltip: s.text('Refresh', 'تحديث'),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextButton(
            onPressed: () async {
              bool allowed = false;
              try {
                allowed = await WorkoutPushRegistration.enable(
                  ref.read(memberAuthApiProvider),
                  s.ar ? 'ar' : 'en',
                  ask: true,
                );
              } catch (_) {}
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      allowed
                          ? s.text(
                              'Push notifications enabled',
                              'تم تفعيل إشعارات الجهاز',
                            )
                          : s.text(
                              'Push unavailable or permission denied. Your inbox still works.',
                              'إشعارات الجهاز غير متاحة أو الإذن مرفوض. صندوق الإشعارات يعمل.',
                            ),
                    ),
                  ),
                );
              }
            },
            child: Text(
              s.text('Enable Android notifications', 'تفعيل إشعارات أندرويد'),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null)
            TextButton(
              onPressed: () => load(items.isEmpty),
              child: Text(s.text('Retry', 'إعادة المحاولة')),
            ),
          if (!loading && items.isEmpty)
            Text(
              s.text(
                'No workout notifications yet',
                'لا توجد إشعارات تمارين بعد',
              ),
            ),
          for (final item in items)
            ListTile(
              leading: Icon(
                item['read'] == true
                    ? Icons.mark_email_read_outlined
                    : Icons.mark_email_unread_outlined,
              ),
              title: Text(
                s.text('Your workout plan is ready!', 'جدول تمارينك جاهز!'),
              ),
              subtitle: Text(
                s.text(
                  'Open Workouts to view your plan.',
                  'افتح التمارين للاطلاع على جدولك.',
                ),
              ),
              onTap: () async {
                final api = ref.read(memberAuthApiProvider);
                try {
                  await api.readWorkoutNotification(item['id']);
                  if (!mounted) return;
                  setState(() => item['read'] = true);
                  final uid = ref.read(authStateProvider).value?.uid;
                  if (uid != null) ref.invalidate(workoutInboxProvider(uid));
                  if (context.mounted) {
                    await openAssignedProgram(context, api, item['programId']);
                  }
                } catch (_) {
                  if (mounted) setState(() => error = 'failed');
                }
              },
            ),
          if (cursor != null)
            TextButton(
              onPressed: loading ? null : () => load(false),
              child: Text(s.text('Load more', 'تحميل المزيد')),
            ),
        ],
      ),
    );
  }
}
