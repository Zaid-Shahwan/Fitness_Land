import '../membership/membership_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_spacing.dart';
import '../../l10n/app_localizations.dart';
import '../authentication/application/auth_providers.dart';
import 'application/profile_providers.dart';
import 'member_account_panel.dart';
import 'profile_photo.dart';
import 'package:package_info_plus/package_info_plus.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final user = ref.watch(authStateProvider).value;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (user != null) ...[
            Text(l10n.accountTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Builder(
              builder: (context) {
                final snapshot = ref.watch(memberProfileProvider(user.uid));
                if (snapshot.hasError) {
                  return Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        isArabic
                            ? 'تعذر تحميل بيانات العضوية.'
                            : 'Could not load membership details.',
                      ),
                    ),
                  );
                }

                if (snapshot.isLoading) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }

                if (snapshot.value == null) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        isArabic
                            ? 'لم يتم العثور على بيانات العضوية.'
                            : 'No membership record was found.',
                      ),
                    ),
                  );
                }

                final member = snapshot.value!;
                final fullName = member['fullName']?.toString() ?? '';
                final membershipNumber =
                    member['membershipNumber']?.toString() ?? '';
                final planId = membershipPlan(context, member);
                final status = member['status']?.toString() ?? '';
                final expiryText = membershipDate(
                  context,
                  member['expirationDate'] ?? member['expiresAt'],
                );
                final statusText = switch (status) {
                  'active' => isArabic ? 'فعّال' : 'Active',
                  'pending_activation' =>
                    isArabic ? 'بانتظار التفعيل' : 'Pending activation',
                  'expired' => isArabic ? 'منتهي' : 'Expired',
                  _ => status,
                };

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProfilePhoto(key: ValueKey(user.uid), uid: user.uid),
                        _ProfileDetail(
                          label: isArabic ? 'الاسم الكامل' : 'Full name',
                          value: fullName.isEmpty ? '—' : fullName,
                        ),
                        _ProfileDetail(
                          label: isArabic ? 'رقم العضوية' : 'Membership number',
                          value: membershipNumber,
                        ),
                        _ProfileDetail(
                          label: isArabic ? 'نوع الاشتراك' : 'Membership plan',
                          value: planId,
                        ),
                        _ProfileDetail(
                          label: isArabic
                              ? 'حالة الاشتراك'
                              : 'Membership status',
                          value: statusText,
                        ),
                        _ProfileDetail(
                          label: isArabic
                              ? 'تاريخ انتهاء الاشتراك'
                              : 'Expiry date',
                          value: expiryText,
                        ),
                        const SizedBox(height: AppSpacing.section),
                        MemberAccountPanel(
                          key: ValueKey('account-${user.uid}'),
                          membershipNumber: membershipNumber,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
              icon: const Icon(Icons.logout),
              label: Text(l10n.signOut),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            const SizedBox(height: AppSpacing.lg),
          ],
          Text(l10n.settingsTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.settingsLanguage, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
              ButtonSegment(value: 'ar', label: Text(l10n.languageArabic)),
            ],
            selected: {languageCode == 'ar' ? 'ar' : 'en'},
            onSelectionChanged: (selection) =>
                controller.setLocale(Locale(selection.first)),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.settingsTheme, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(l10n.themeSystem),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(l10n.themeLight),
              ),
              ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (selection) =>
                controller.setThemeMode(selection.first),
          ),
          const SizedBox(height: AppSpacing.lg),
          ExpansionTile(
            title: Text(isArabic ? 'المساعدة والدعم' : 'Help and support'),
            children: [
              ListTile(
                title: Text(
                  isArabic
                      ? 'تجديد الاشتراك أو تصحيح بيانات العضوية'
                      : 'Renew or correct a membership',
                ),
                subtitle: Text(
                  isArabic
                      ? 'راجع استقبال النادي برقم عضويتك.'
                      : 'Contact gym reception with your membership number.',
                ),
              ),
              ListTile(
                title: Text(
                  isArabic ? 'نسيت كلمة المرور؟' : 'Forgot your password?',
                ),
                subtitle: Text(
                  isArabic
                      ? 'اطلب من الاستقبال التحقق من هويتك وإصدار رمز إعادة تعيين.'
                      : 'Ask reception to verify your identity and issue a reset code.',
                ),
              ),
            ],
          ),
          ListTile(
            title: Text(isArabic ? 'حول التطبيق' : 'About the app'),
            onTap: () async {
              try {
                final info = await PackageInfo.fromPlatform();
                if (context.mounted) {
                  showAboutDialog(
                    context: context,
                    applicationName: l10n.appName,
                    applicationVersion: '${info.version} (${info.buildNumber})',
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isArabic
                            ? 'تعذر تحميل الإصدار.'
                            : 'Could not load version information.',
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
