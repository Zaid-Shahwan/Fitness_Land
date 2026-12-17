/// Presentation calculations mirror the backend's exclusive expiry and ceil days.
/// This model never grants access or changes server membership state.
class MembershipSummary {
  MembershipSummary(this.data, {DateTime? now})
    : now = (now ?? DateTime.now()).toUtc();
  final Map<String, dynamic> data;
  final DateTime now;

  static DateTime? parseDate(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:$|T)').firstMatch(value);
    if (match == null) return null;
    final year = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final day = int.parse(match[3]!);
    final calendar = DateTime.utc(year, month, day);
    if (calendar.year != year ||
        calendar.month != month ||
        calendar.day != day) {
      return null;
    }
    return DateTime.tryParse(
      value.length == 10 ? '${value}T00:00:00Z' : value,
    )?.toUtc();
  }

  DateTime? get start => parseDate(data['startsAt'] ?? data['startDate']);
  DateTime? get end {
    if (data['expiresAt'] != null) return parseDate(data['expiresAt']);
    final date = parseDate(data['expirationDate']);
    return date?.add(const Duration(days: 1));
  }

  Object? get displayStart => data['startDate'] ?? data['startsAt'];
  Object? get displayEnd => data['expirationDate'] ?? data['expiresAt'];
  String get status {
    final saved = data['status']?.toString() ?? '';
    if (['suspended', 'cancelled', 'deleting'].contains(saved)) return saved;
    if (saved == 'expired' || (end != null && !end!.isAfter(now))) {
      return 'expired';
    }
    if (saved == 'active' && start != null && start!.isAfter(now)) {
      return 'upcoming';
    }
    if (saved == 'active' && end == null) return 'unknown';
    if (saved == 'active' && (remainingDays ?? 8) <= 7) return 'expiring_soon';
    return saved;
  }

  int? get remainingDays {
    if (data['status'] == 'expired') return 0;
    final expiry = end;
    if (expiry == null) return null;
    return (expiry.difference(now).inMicroseconds / Duration.microsecondsPerDay)
        .ceil()
        .clamp(0, 1000000);
  }

  double? get elapsedFraction {
    final from = start, to = end;
    if (from == null || to == null || !to.isAfter(from)) return null;
    return (now.difference(from).inMicroseconds /
            to.difference(from).inMicroseconds)
        .clamp(0.0, 1.0);
  }
}
