import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/firebase/admin_api_service.dart';

class AnnouncementDialog extends StatefulWidget {
  const AnnouncementDialog({super.key, required this.api});
  final AdminApiService api;
  @override
  State<AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<AnnouncementDialog> {
  final form = GlobalKey<FormState>();
  final random = Random.secure();
  late final requestId = List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  String en = '', ar = '', days = '7';
  bool busy = false, failed = false;
  String t(String english, String arabic) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;
  Future<void> publish() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.api.publishAnnouncement({
        'requestId': requestId,
        'title': en.trim(),
        'titleAr': ar.trim(),
        'days': int.parse(days),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(t('Gym announcement', 'إعلان النادي')),
      scrollable: true,
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              enabled: !busy,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: t('English headline', 'العنوان بالإنجليزية'),
              ),
              onChanged: (v) => en = v,
              validator: (_) => en.trim().isEmpty && ar.trim().isEmpty
                  ? t(
                      'Enter a headline in either language.',
                      'أدخل عنواناً بإحدى اللغتين.',
                    )
                  : null,
            ),
            TextFormField(
              enabled: !busy,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: t('Arabic headline', 'العنوان بالعربية'),
              ),
              onChanged: (v) => ar = v,
            ),
            TextFormField(
              enabled: !busy,
              initialValue: days,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t('Days to display', 'مدة العرض بالأيام'),
              ),
              onChanged: (v) => days = v,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 1 || n > 90 ? '1–90' : null;
              },
            ),
            if (busy) const LinearProgressIndicator(),
            if (failed)
              Text(
                t(
                  'Could not confirm publication. Retry with the same headline.',
                  'تعذر تأكيد النشر. حاول مجدداً بنفس العنوان.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(t('Cancel', 'إلغاء')),
        ),
        FilledButton(
          onPressed: busy ? null : publish,
          child: Text(t('Publish to members', 'النشر للأعضاء')),
        ),
      ],
    ),
  );
}
