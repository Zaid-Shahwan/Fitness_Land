import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../authentication/application/auth_providers.dart';

class MembershipDetails extends StatelessWidget {
  const MembershipDetails({super.key, required this.member});
  final Map<String, dynamic> member;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    String date(Object? value) {
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      return parsed == null ? '—' : parsed.toIso8601String().substring(0, 10);
    }

    final status = member['status']?.toString() ?? '';
    final statuses = ar
        ? {
            'active': 'نشطة',
            'expired': 'منتهية',
            'suspended': 'موقوفة',
            'cancelled': 'ملغاة',
            'pending_activation': 'بانتظار التفعيل',
          }
        : {
            'active': 'Active',
            'expired': 'Expired',
            'suspended': 'Suspended',
            'cancelled': 'Cancelled',
            'pending_activation': 'Pending activation',
          };
    final notice = member['notStarted'] == true
        ? t('Your subscription has not started yet.', 'لم يبدأ اشتراكك بعد.')
        : status == 'expired'
        ? t(
            'Your subscription has expired. Contact the gym to renew your membership.',
            'انتهى اشتراكك. تواصل مع النادي لتجديد عضويتك.',
          )
        : ['suspended', 'cancelled'].contains(status)
        ? t(
            'Contact the gym about your membership status.',
            'تواصل مع النادي بخصوص حالة عضويتك.',
          )
        : (member['remainingDays'] as num? ?? 0) <= 7
        ? t(
            'Your subscription expires soon. Contact the gym to renew.',
            'ينتهي اشتراكك قريباً. تواصل مع النادي للتجديد.',
          )
        : null;
    final plan = member['planName']?.toString();
    final rows = <String, String>{
      t('Membership number', 'رقم العضوية'):
          member['membershipNumber']?.toString() ?? '—',
      t('Full name', 'الاسم الكامل'): member['fullName']?.toString() ?? '—',
      t('Plan', 'الخطة'):
          (plan?.isNotEmpty == true ? plan : member['planId']?.toString()) ??
          '—',
      t('Status', 'الحالة'): statuses[status] ?? '—',
      t('Remaining days', 'الأيام المتبقية'): '${member['remainingDays'] ?? 0}',
      t('Start date', 'تاريخ البداية'): date(
        member['startDate'] ?? member['startsAt'],
      ),
      t('Expiration date', 'تاريخ الانتهاء'): date(
        member['expirationDate'] ?? member['expiresAt'],
      ),
      t('Account setup', 'إعداد الحساب'): member['activated'] == true
          ? t('Complete', 'مكتمل')
          : t('Pending', 'قيد الانتظار'),
      t('Created', 'تاريخ الإنشاء'): date(member['createdAt']),
      t('Last updated', 'آخر تحديث'): date(member['updatedAt']),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(notice),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final row in rows.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(row.key)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: SelectableText(
                            row.value.isEmpty ? '—' : row.value,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class MembershipPage extends ConsumerWidget {
  const MembershipPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accountAccessProvider);
    final member = access.value?['member'];
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).navMembership),
        actions: [
          IconButton(
            tooltip: ar ? 'تحديث' : 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(accountAccessProvider),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (access.isLoading) const LinearProgressIndicator(),
          if (member is Map<String, dynamic>)
            MembershipDetails(member: member)
          else
            Text(
              ar
                  ? 'تعذر تحميل تفاصيل العضوية.'
                  : 'Membership details are unavailable.',
            ),
        ],
      ),
    );
  }
}
