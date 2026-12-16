import '../membership/membership_format.dart';
import '../membership/membership_summary.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';

class MemberPass extends StatelessWidget {
  const MemberPass({super.key, required this.member});
  final Map<String, dynamic> member;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    final summary = MembershipSummary(member);
    final days = summary.remainingDays;
    final status = switch (member['status']) {
      'active' => t('Active membership', 'عضوية نشطة'),
      'expired' => t('Expired membership', 'عضوية منتهية'),
      'suspended' => t('Suspended membership', 'عضوية موقوفة'),
      'cancelled' => t('Cancelled membership', 'عضوية ملغاة'),
      'pending_activation' => t('Pending activation', 'بانتظار التفعيل'),
      _ => t('Membership', 'العضوية'),
    };
    Widget detail(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFFCDDEEF), fontSize: 13),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF102B49), Color(0xFF235F97)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.card_membership_rounded,
                color: Color(0xFF9AC9FA),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            days == null ? '—' : '$days',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t('Days remaining', 'الأيام المتبقية'),
            style: const TextStyle(color: Color(0xFFCDDEEF)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Color(0xFF567B9F), height: 1),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final split =
                  constraints.maxWidth >= 260 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              final width = split
                  ? (constraints.maxWidth - 20) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 20,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: width,
                    child: detail(
                      t('Membership number', 'رقم العضوية'),
                      member['membershipNumber']?.toString() ?? '—',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: detail(
                      t('Expires on', 'تاريخ الانتهاء'),
                      membershipDate(context, summary.displayEnd),
                    ),
                  ),
                ],
              );
            },
          ),
          if (member['status'] == 'active' && days != null && days <= 7) ...[
            const SizedBox(height: 12),
            Text(
              t(
                'Your membership expires soon. Contact reception to renew.',
                'اشتراكك قرب ينتهي. تواصل مع الاستقبال للتجديد.',
              ),
              style: const TextStyle(color: Color(0xFFFFD99D), height: 1.5),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              side: const BorderSide(color: Color(0xFF9AC9FA)),
            ),
            onPressed: () => context.go(AppRoutes.membership),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(t('Membership details', 'تفاصيل العضوية')),
          ),
        ],
      ),
    );
  }
}
