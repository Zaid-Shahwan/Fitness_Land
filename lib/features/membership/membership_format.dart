import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'membership_summary.dart';

/// Use stored calendar dates without conversion to the phone's timezone.
String membershipDate(BuildContext context, Object? value) {
  final date = MembershipSummary.parseDate(value);
  return date == null
      ? '—'
      : MaterialLocalizations.of(context).formatShortDate(date);
}

String membershipPlan(BuildContext context, Map<String, dynamic> member) {
  final l = AppLocalizations.of(context);
  final name = (member['planName'] as String? ?? '').trim();
  final id = (member['planId'] as String? ?? '').trim();
  String? known(String key) => switch (key.toLowerCase()) {
    'month' || 'monthly' || 'monthly membership' => l.membershipMonthly,
    'quarter' || 'quarterly' || '3_months' => l.membershipQuarterly,
    '6_months' || 'semiannual' => l.membershipHalfYear,
    'year' || 'yearly' || 'annual' || 'annual membership' => l.membershipYearly,
    'week' || 'weekly' => l.membershipWeekly,
    'day' || 'daily' => l.membershipDaily,
    _ => null,
  };
  // Preserve administrator-authored names. Never expose an opaque plan ID.
  return name.isNotEmpty
      ? known(name) ?? name
      : known(id) ?? l.membershipCustom;
}

String membershipStatus(BuildContext context, String status) {
  final l = AppLocalizations.of(context);
  return switch (status) {
    'active' => l.membershipActive,
    'expiring_soon' => l.membershipSoon,
    'expired' => l.membershipExpired,
    'suspended' => l.membershipSuspended,
    'cancelled' => l.membershipCancelled,
    'pending_activation' => l.membershipPending,
    'upcoming' => l.membershipUpcoming,
    _ => l.membershipUnknown,
  };
}
