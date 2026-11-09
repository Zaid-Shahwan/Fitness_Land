import 'package:flutter/material.dart';
import '../../services/firebase/admin_api_service.dart';

class RenewalHistoryDialog extends StatefulWidget {
  const RenewalHistoryDialog({
    super.key,
    required this.api,
    required this.memberId,
  });
  final AdminApiService api;
  final String memberId;
  @override
  State<RenewalHistoryDialog> createState() => _RenewalHistoryDialogState();
}

class _RenewalHistoryDialogState extends State<RenewalHistoryDialog> {
  final _rows = <Map<String, dynamic>>[];
  String? _cursor;
  bool _busy = false, _failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final page = await widget.api.getRenewals(
        widget.memberId,
        cursor: _cursor,
      );
      if (!mounted) return;
      setState(() {
        _rows.addAll((page['renewals'] as List).cast<Map<String, dynamic>>());
        _rows.sort(
          (a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'),
        );
        _cursor = page['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    String date(Object? value) =>
        DateTime.tryParse('$value')?.toIso8601String().substring(0, 10) ?? '—';
    return AlertDialog(
      title: Text(t('Renewal history', 'سجل التجديدات')),
      content: SizedBox(
        width: 460,
        height: 350,
        child: ListView(
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (!_busy && !_failed && _rows.isEmpty)
              Text(t('No renewals recorded.', 'لا توجد تجديدات مسجلة.')),
            for (final row in _rows)
              ListTile(
                title: Text(
                  '${date(row['createdAt'])} • ${row['days']} ${t('days', 'يوماً')}',
                ),
                subtitle: Text(
                  '${row['planName'] ?? ''}\n${t('Previous expiry', 'الانتهاء السابق')}: ${date(row['previousExpiresAt'])}\n${t('New expiry', 'الانتهاء الجديد')}: ${date(row['expiresAt'])}',
                ),
              ),
            if (!_busy && (_failed || _cursor != null))
              TextButton(
                onPressed: _load,
                child: Text(
                  _failed
                      ? t('Try again', 'حاول مرة أخرى')
                      : t('Load more', 'تحميل المزيد'),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Close', 'إغلاق')),
        ),
      ],
    );
  }
}
