import '../workouts/workout_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/auth_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import '../authentication/presentation/auth_error_text.dart';

class MemberAccountPanel extends ConsumerStatefulWidget {
  const MemberAccountPanel({super.key, required this.membershipNumber});
  final String membershipNumber;
  @override
  ConsumerState<MemberAccountPanel> createState() => _MemberAccountPanelState();
}

class _MemberAccountPanelState extends ConsumerState<MemberAccountPanel> {
  Future<Map<String, dynamic>>? details;
  bool busy = false;
  String t(String en, String ar) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  void refresh() {
    final next = ref.read(memberAuthApiProvider).account();
    setState(() {
      details = next;
    });
  }

  Future<void> update(Map<String, dynamic> patch) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await ref.read(memberAuthApiProvider).updateAccount(patch);
      if (!mounted) return;
      refresh();
      ref.invalidate(accountAccessProvider);
    } catch (_) {
      if (mounted) {
        message(
          t(
            'Could not save changes. Try again.',
            'تعذر حفظ التغييرات. حاول مجدداً.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> editName(String previous) async {
    var name = previous;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Preferred name', 'الاسم المفضل')),
        content: TextFormField(
          initialValue: name,
          maxLength: 80,
          onChanged: (v) => name = v.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name),
            child: Text(t('Save', 'حفظ')),
          ),
        ],
      ),
    );
    if (value != null && mounted) await update({'preferredName': value});
  }

  Future<void> password() async {
    var current = '', replacement = '';
    final form = GlobalKey<FormState>();
    final submit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Change password', 'تغيير كلمة المرور')),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  'Sign in again after saving your new password.',
                  'سجّل الدخول مجدداً بعد حفظ كلمة المرور الجديدة.',
                ),
              ),
              TextFormField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: t('Current password', 'كلمة المرور الحالية'),
                ),
                onChanged: (v) => current = v,
                validator: (v) =>
                    v == null || v.isEmpty ? t('Required', 'مطلوب') : null,
              ),
              TextFormField(
                obscureText: true,
                maxLength: 128,
                decoration: InputDecoration(
                  labelText: t('New password', 'كلمة المرور الجديدة'),
                ),
                onChanged: (v) => replacement = v,
                validator: (v) =>
                    v == null ||
                        v.length < 8 ||
                        v == current ||
                        v.trim().toUpperCase() == widget.membershipNumber
                    ? t(
                        'Use a different password of 8–128 characters.',
                        'استخدم كلمة مرور مختلفة من 8 إلى 128 حرفاً.',
                      )
                    : null,
              ),
              TextFormField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: t(
                    'Confirm new password',
                    'تأكيد كلمة المرور الجديدة',
                  ),
                ),
                validator: (v) => v != replacement
                    ? t(
                        'Passwords do not match.',
                        'كلمتا المرور غير متطابقتين.',
                      )
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: Text(t('Save', 'حفظ')),
          ),
        ],
      ),
    );
    if (submit != true || !mounted) return;
    setState(() => busy = true);
    try {
      await ref
          .read(memberAuthApiProvider)
          .changePassword(current, replacement);
    } on AuthException catch (e) {
      if (mounted) {
        message(authErrorMessage(AppLocalizations.of(context), e.code));
      }
    } catch (_) {
      if (mounted) {
        message(
          t(
            'Could not confirm the change. Try signing in again.',
            'تعذر تأكيد التغيير. جرّب تسجيل الدخول مجدداً.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String notice(Map<String, dynamic> event) {
    final days = event['days'];
    return switch (event['kind']) {
      'workout_assigned' => t(
        'Your workout plan is ready!',
        'جدول تمارينك جاهز!',
      ),
      'expiry' => t(
        'Membership expires in $days days.',
        'ينتهي الاشتراك خلال $days أيام.',
      ),
      'renewed' => t(
        'Membership renewed for $days days.',
        'تم تجديد الاشتراك لمدة $days أيام.',
      ),
      'reset_code_issued' => t(
        'Reception issued a password reset code.',
        'أصدر الاستقبال رمزاً لإعادة تعيين كلمة المرور.',
      ),
      'password_reset' => t(
        'Your password was reset.',
        'تمت إعادة تعيين كلمة المرور.',
      ),
      'password_changed' => t(
        'Your password was changed.',
        'تغيرت كلمة المرور.',
      ),
      'announcement' => [
        t(event['title'], event['titleAr']),
        event['title'],
        event['titleAr'],
      ].whereType<String>().firstWhere((s) => s.isNotEmpty, orElse: () => ''),
      _ => t('Account update', 'تحديث الحساب'),
    };
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text(t('Account and notifications', 'الحساب والإشعارات')),
    onExpansionChanged: (open) {
      if (open) refresh();
    },
    children: [
      if (details != null)
        FutureBuilder<Map<String, dynamic>>(
          future: details,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: refresh,
                child: Text(
                  t(
                    'Could not load account. Retry',
                    'تعذر تحميل الحساب. حاول مجدداً',
                  ),
                ),
              );
            }
            final data = snapshot.requireData,
                prefs = data['preferences'] as Map;
            final notifications = (data['notices'] as List)
                .cast<Map<String, dynamic>>();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  title: Text(t('Preferred name', 'الاسم المفضل')),
                  subtitle: Text(data['preferredName'] as String),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: busy ? null : () => editName(data['preferredName']),
                ),
                ListTile(
                  title: Text(t('Change password', 'تغيير كلمة المرور')),
                  leading: const Icon(Icons.lock_outline),
                  onTap: busy ? null : password,
                ),
                for (final (key, label) in [
                  (
                    'privateGreeting',
                    t('Hide my name on Home', 'إخفاء اسمي في الرئيسية'),
                  ),
                  (
                    'reminders',
                    t(
                      'Expiry reminders in my inbox',
                      'تذكيرات الانتهاء في صندوق الإشعارات',
                    ),
                  ),
                  (
                    'renewals',
                    t(
                      'Renewal notices in my inbox',
                      'إشعارات التجديد في صندوق الإشعارات',
                    ),
                  ),
                  (
                    'announcements',
                    t(
                      'Gym announcements in my inbox',
                      'إعلانات النادي في صندوق الإشعارات',
                    ),
                  ),
                ])
                  SwitchListTile(
                    title: Text(label),
                    value: prefs[key] == true,
                    onChanged: busy ? null : (v) => update({key: v}),
                  ),
                Text(
                  t('Inbox', 'صندوق الإشعارات'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (notifications.isEmpty)
                  Text(t('No notifications yet.', 'لا توجد إشعارات بعد.')),
                for (final event in notifications)
                  ListTile(
                    title: Text(notice(event)),
                    leading: event['kind'] == 'workout_assigned'
                        ? Icon(
                            event['read'] == true
                                ? Icons.mark_email_read_outlined
                                : Icons.mark_email_unread_outlined,
                          )
                        : null,
                    onTap: event['kind'] == 'workout_assigned'
                        ? () async {
                            final api = ref.read(memberAuthApiProvider);
                            try {
                              await api.readWorkoutNotification(event['id']);
                              if (!mounted) return;
                              final uid = ref
                                  .read(authStateProvider)
                                  .value
                                  ?.uid;
                              if (uid != null) {
                                ref.invalidate(workoutInboxProvider(uid));
                              }
                              setState(() => event['read'] = true);
                              if (context.mounted) {
                                await openAssignedProgram(
                                  context,
                                  api,
                                  event['programId'],
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      t(
                                        'Could not open. Retry.',
                                        'تعذر الفتح. أعد المحاولة.',
                                      ),
                                    ),
                                  ),
                                );
                              }
                            }
                          }
                        : null,
                    subtitle: event['date'] == null
                        ? null
                        : Text(
                            MaterialLocalizations.of(context).formatMediumDate(
                              DateTime.parse(event['date']).toLocal(),
                            ),
                          ),
                  ),
              ],
            );
          },
        ),
    ],
  );
}
