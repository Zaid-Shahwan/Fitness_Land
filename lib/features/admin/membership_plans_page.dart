import 'package:flutter/material.dart';
import '../../services/firebase/admin_api_service.dart';

class MembershipPlansPage extends StatefulWidget {
  const MembershipPlansPage({super.key, required this.api});
  final AdminApiService api;
  @override
  State<MembershipPlansPage> createState() => _MembershipPlansPageState();
}

class _MembershipPlansPageState extends State<MembershipPlansPage> {
  late Future<Map<String, dynamic>> _plans;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _plans = widget.api.getPlans();
  }

  String t(String en, String ar) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  Future<void> _edit([Map<String, dynamic>? plan]) async {
    final form = GlobalKey<FormState>();
    final id = TextEditingController(text: plan?['id']?.toString() ?? '');
    final name = TextEditingController(text: plan?['name']?.toString() ?? '');
    final days = TextEditingController(text: '${plan?['durationDays'] ?? 30}');
    var active = plan?['active'] != false;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(t('Membership plan', 'خطة العضوية')),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: id,
                  enabled: plan == null,
                  decoration: InputDecoration(
                    labelText: t('Plan ID', 'رمز الخطة'),
                  ),
                  validator: (value) =>
                      RegExp(
                        r'^[A-Za-z0-9_-]{1,60}$',
                      ).hasMatch(value?.trim() ?? '')
                      ? null
                      : t(
                          'Use letters, numbers, _ or -',
                          'استخدم أحرفاً إنجليزية أو أرقاماً أو _ أو -',
                        ),
                ),
                TextFormField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: t('Plan name', 'اسم الخطة'),
                  ),
                  validator: (value) =>
                      (value?.trim().length ?? 0) >= 2 &&
                          value!.trim().length <= 100
                      ? null
                      : t(
                          'Enter 2–100 characters',
                          'أدخل من حرفين إلى 100 حرف',
                        ),
                ),
                TextFormField(
                  controller: days,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: t('Duration in days', 'المدة بالأيام'),
                  ),
                  validator: (value) {
                    final n = int.tryParse(value ?? '');
                    return n != null && n > 0 && n <= 366
                        ? null
                        : t('Enter 1–366 days', 'أدخل من 1 إلى 366 يوماً');
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Available for renewal', 'متاحة للتجديد')),
                  value: active,
                  onChanged: (v) => update(() => active = v),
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
                if (form.currentState!.validate()) {
                  Navigator.pop(context, <String, dynamic>{
                    'id': id.text.trim(),
                    'name': name.text.trim(),
                    'durationDays': int.parse(days.text),
                    'active': active,
                  });
                }
              },
              child: Text(t('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    id.dispose();
    name.dispose();
    days.dispose();
    if (value == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final planId = value.remove('id') as String;
      await widget.api.savePlan(planId, value);
      if (mounted) setState(() => _plans = widget.api.getPlans());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not save the plan. Try again.',
                'تعذر حفظ الخطة. حاول مرة أخرى.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Membership plans', 'خطط العضوية'))),
    floatingActionButton: FloatingActionButton(
      onPressed: _busy ? null : () => _edit(),
      tooltip: t('Add plan', 'إضافة خطة'),
      child: const Icon(Icons.add),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _plans,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _plans = widget.api.getPlans()),
              child: Text(t('Try again', 'حاول مرة أخرى')),
            ),
          );
        }
        final plans = (snapshot.data?['plans'] as List? ?? [])
            .cast<Map<String, dynamic>>();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (_busy) const LinearProgressIndicator(),
            Text(
              t(
                'Changes apply to future renewals. Existing subscriptions keep their dates.',
                'تطبق التغييرات على التجديدات القادمة. تبقى تواريخ الاشتراكات الحالية كما هي.',
              ),
            ),
            if (plans.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  t(
                    'No plans yet. Add your first plan.',
                    'لا توجد خطط بعد. أضف خطتك الأولى.',
                  ),
                ),
              ),
            for (final plan in plans)
              Card(
                child: ListTile(
                  title: Text(plan['name'].toString()),
                  subtitle: Text(
                    '${plan['id']} • ${plan['durationDays']} ${t('days', 'يوماً')} • ${plan['active'] == true ? t('Available', 'متاحة') : t('Disabled', 'معطلة')}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: _busy ? null : () => _edit(plan),
                ),
              ),
          ],
        );
      },
    ),
  );
}
