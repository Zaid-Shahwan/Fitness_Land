import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/membership/membership_summary.dart';

void main() {
  final start = DateTime.utc(2026, 1, 1);
  final end = DateTime.utc(2026, 2, 1);
  MembershipSummary summary(DateTime now, {String status = 'active'}) =>
      MembershipSummary({
        'status': status,
        'startsAt': start.toIso8601String(),
        'expiresAt': end.toIso8601String(),
      }, now: now);
  test(
    'exclusive expiry, ceil days and elapsed fraction match lifecycle rules',
    () {
      final mid = summary(DateTime.utc(2026, 1, 16, 12));
      expect(mid.remainingDays, 16);
      expect(mid.elapsedFraction, .5);
      expect(
        summary(end.subtract(const Duration(seconds: 1))).remainingDays,
        1,
      );
      expect(summary(end).remainingDays, 0);
      expect(summary(end).elapsedFraction, 1);
      expect(summary(end).status, 'expired');
      expect(summary(end.add(const Duration(days: 10))).elapsedFraction, 1);
    },
  );
  test('future starts and explicit states are preserved', () {
    expect(summary(start.subtract(const Duration(days: 2))).elapsedFraction, 0);
    expect(summary(start.subtract(const Duration(days: 2))).status, 'upcoming');
    expect(summary(start, status: 'expired').remainingDays, 0);
    expect(summary(end, status: 'suspended').status, 'suspended');
    expect(summary(end, status: 'cancelled').status, 'cancelled');
    expect(
      summary(end.subtract(const Duration(days: 7))).status,
      'expiring_soon',
    );
    expect(summary(end.subtract(const Duration(days: 8))).status, 'active');
  });
  test('invalid, reversed and missing dates never produce false progress', () {
    for (final value in [null, '', 'wrong', '2026-02-30', '2026-13-01']) {
      expect(MembershipSummary.parseDate(value), isNull);
      final model = MembershipSummary({'status': 'active', 'expiresAt': value});
      expect(model.elapsedFraction, isNull);
      expect(model.remainingDays, isNull);
    }
    final reversed = MembershipSummary({
      'startsAt': end.toIso8601String(),
      'expiresAt': start.toIso8601String(),
    });
    expect(reversed.elapsedFraction, isNull);
  });
  test(
    'calendar-only expiration is inclusive, leap days and offsets are valid',
    () {
      final model = MembershipSummary({
        'startDate': '2024-02-01',
        'expirationDate': '2024-02-29',
        'status': 'active',
      }, now: DateTime.utc(2024, 2, 29, 12));
      expect(model.end, DateTime.utc(2024, 3, 1));
      expect(model.remainingDays, 1);
      expect(
        MembershipSummary.parseDate('2026-01-01T03:00:00+03:00'),
        DateTime.utc(2026, 1, 1),
      );
      expect(MembershipSummary.parseDate('2025-02-29'), isNull);
    },
  );
}
