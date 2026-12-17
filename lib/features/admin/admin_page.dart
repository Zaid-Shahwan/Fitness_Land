import 'dart:math';
import '../../core/theme/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/settings/settings_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../services/firebase/admin_api_service.dart';
import '../../services/firebase/firebase_providers.dart';
import '../authentication/application/auth_providers.dart';
import 'admin_strings.dart';
import 'admin_design.dart';
import 'member_excel_service.dart';
import 'member_import_panel.dart';
import 'membership_plans_page.dart';
import 'announcement_dialog.dart';
import 'renewal_history_dialog.dart';
import 'admin_trainers_panel.dart';
import '../trainer/trainer_strings.dart';

class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({super.key});
  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  late final AdminApiService _api;
  late Future<Map<String, dynamic>> _dashboard;
  Future<Map<String, dynamic>>? _history;
  final _visitedTabs = <int>{0};
  final _search = TextEditingController();
  final _members = <Map<String, dynamic>>[];
  final _renewalRequests = <String, String>{};
  int _tab = 0;
  bool _busy = false, _importBusy = false;
  Map<String, dynamic>? _resumeJob;
  int _importVersion = 0;
  String _field = 'fullName', _status = '', _query = '';
  String? _cursor, _error;
  @override
  void initState() {
    super.initState();
    _api = ref.read(adminApiServiceProvider);
    _refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _refresh() {
    _dashboard = _api.getDashboard();
    if (_history != null) _history = _api.getHistory();
    // FutureBuilder subscribes immediately through the IndexedStack.
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.code);
    } catch (_) {
      if (mounted) setState(() => _error = 'service_unavailable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadMembers({bool reset = false}) => _run(() async {
    final result = await _api.getMembers(
      cursor: reset ? null : _cursor,
      query: _query,
      field: _field,
      status: _status,
    );
    if (!mounted) return;
    setState(() {
      if (reset) _members.clear();
      _members.addAll((result['members'] as List).cast<Map<String, dynamic>>());
      _cursor = result['nextCursor'] as String?;
    });
  });
  Future<bool> _ask(String message) async {
    final s = AdminStrings(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(s.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(s.t('confirm')),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _addMember() async {
    final s = AdminStrings(context);
    final form = GlobalKey<FormState>();
    final controllers = {
      for (final field in [
        'membershipNumber',
        'fullName',
        'phoneNumber',
        'planId',
        'days',
      ])
        field: TextEditingController(text: field == 'days' ? '30' : ''),
    };
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('addMember')),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in controllers.entries)
                TextFormField(
                  controller: entry.value,
                  decoration: InputDecoration(labelText: s.t(entry.key)),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (entry.key == 'membershipNumber' &&
                        !RegExp(r'^[A-Za-z0-9-]{1,30}$').hasMatch(text)) {
                      return s.t('invalid_member_data');
                    }
                    if (entry.key == 'fullName' &&
                        (text.length < 2 || text.length > 100)) {
                      return s.t('invalid_full_name');
                    }
                    if (entry.key == 'days') {
                      final days = int.tryParse(text);
                      if (days == null || days < 1 || days > 366) {
                        return s.t('invalid_renewal');
                      }
                    }
                    return null;
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              Navigator.pop(context, <String, dynamic>{
                for (final entry in controllers.entries)
                  if (entry.key != 'days') entry.key: entry.value.text.trim(),
                'durationDays': int.parse(controllers['days']!.text.trim()),
              });
            },
            child: Text(s.t('save')),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (values == null || !mounted) return;
    await _run(() async {
      await _api.createMember(values);
      _refresh();
    });
    if (mounted && _error == null) await _loadMembers(reset: true);
  }

  Future<void> _edit(Map<String, dynamic> member) async {
    final s = AdminStrings(context);
    final form = GlobalKey<FormState>();
    final controllers = {
      for (final field in ['fullName', 'phoneNumber', 'planId'])
        field: TextEditingController(text: member[field]?.toString() ?? ''),
    };
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('edit')),
        content: SizedBox(
          width: 420,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in controllers.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextFormField(
                        controller: entry.value,
                        decoration: InputDecoration(labelText: s.t(entry.key)),
                        validator: (value) =>
                            entry.key == 'fullName' &&
                                (value == null || value.trim().isEmpty)
                            ? s.t('required')
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, {
                  for (final entry in controllers.entries)
                    entry.key: entry.value.text.trim(),
                });
              }
            },
            child: Text(s.t('save')),
          ),
        ],
      ),
    );
    // Dialog fields can remain mounted during their reverse animation.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (values == null || !mounted) return;
    await _run(() async {
      await _api.updateMember(member['id'] as String, values);
      _refresh();
    });
    if (mounted && _error == null) await _loadMembers(reset: true);
  }

  Future<void> _renew(Map<String, dynamic> member) async {
    final s = AdminStrings(context);
    List<Map<String, dynamic>> plans = [];
    await _run(() async {
      final result = await _api.getPlans();
      plans = (result['plans'] as List)
          .cast<Map<String, dynamic>>()
          .where((p) => p['active'] == true)
          .toList();
    });
    if (!mounted || _error != null) return;
    String? selectedPlan;
    final controller = TextEditingController(text: '30');
    final form = GlobalKey<FormState>();
    final days = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(s.t('renew')),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: '',
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('planId')),
                  items: [
                    DropdownMenuItem(value: '', child: Text(s.t('customDays'))),
                    for (final plan in plans)
                      DropdownMenuItem(
                        value: plan['id'] as String,
                        child: Text(plan['name'].toString()),
                      ),
                  ],
                  onChanged: (value) => update(() {
                    selectedPlan = value == '' ? null : value;
                    if (selectedPlan != null) {
                      controller.text =
                          '${plans.firstWhere((p) => p['id'] == selectedPlan)['durationDays']}';
                    }
                  }),
                ),
                TextFormField(
                  enabled: selectedPlan == null,
                  controller: controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: s.t('days')),
                  validator: (value) {
                    final days = int.tryParse(value ?? '');
                    return days != null && days > 0 && days <= 366
                        ? null
                        : s.t('days');
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, int.parse(controller.text));
                }
              },
              child: Text(s.t('confirm')),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    controller.dispose();
    if (days == null || !mounted) return;
    final key = '${member['id']}-$days-${selectedPlan ?? ''}';
    final requestId = _renewalRequests.putIfAbsent(key, () {
      final random = Random.secure();
      return List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    });
    await _run(() async {
      await _api.renew(
        member['id'] as String,
        days,
        requestId,
        planId: selectedPlan,
      );
      _renewalRequests.remove(key);
      _refresh();
    });
    if (mounted && _error == null) await _loadMembers(reset: true);
  }

  Future<void> _action(String action, Map<String, dynamic> member) async {
    if (action == 'edit') return _edit(member);
    if (action == 'renew') return _renew(member);
    if (action == 'renewalHistory') {
      await showDialog<void>(
        context: context,
        builder: (context) =>
            RenewalHistoryDialog(api: _api, memberId: member['id'] as String),
      );
      return;
    }
    final s = AdminStrings(context);
    if (action == 'view') {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(member['fullName'].toString()),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final field in [
                  'membershipNumber',
                  'email',
                  'phoneNumber',
                  'planId',
                  'memberCategory',
                  'status',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableText(
                      '${s.t(field)}: ${field == 'status' ? s.t(member[field].toString()) : member[field] ?? ''}',
                    ),
                  ),
                Text('${s.t('startDate')}: ${_date(member['startsAt'])}'),
                Text(
                  '${s.t('remainingDays')}: ${member['remainingDays'] ?? 0}',
                ),
                Text(
                  '${s.t('cleanupEligibleAt')}: ${_date(member['cleanupEligibleAt'])}',
                ),
                if (member['cleanupEligible'] == true)
                  Text(s.t('cleanupEligible')),
                Text(
                  '${s.t('expirationDate')}: ${_date(member['expirationDate'] ?? member['expiresAt'])}',
                ),
                Text(
                  s.t(
                    member['activated'] == true ? 'activated' : 'notActivated',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.t('cancel')),
            ),
          ],
        ),
      );
      return;
    }
    if (!await _ask(
          s.t(
            action == 'delete'
                ? 'deletePrompt'
                : action == 'resetCode'
                ? 'resetPrompt'
                : action == 'reissue'
                ? 'reissuePrompt'
                : 'statusPrompt',
          ),
        ) ||
        !mounted) {
      return;
    }
    await _run(() async {
      if (action == 'delete') {
        await _api.deleteMember(member['id'] as String);
      } else if (action == 'resetCode') {
        final result = await _api.resetCode(member['id'] as String);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.t(action)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.t('codeNotice')),
                const SizedBox(height: 16),
                SelectableText(result['activationCode'] as String),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  try {
                    await MemberExcelService.export(
                      'fitness-land-activation-code.csv',
                      [
                        'membershipNumber',
                        'email',
                        'activationCode',
                        'activationCodeExpiresAt',
                      ],
                      [
                        {...result, 'email': member['email']},
                      ],
                    );
                  } catch (_) {
                    if (mounted) setState(() => _error = 'service_unavailable');
                  }
                },
                child: Text(s.t('exportCodes')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(s.t('cancel')),
              ),
            ],
          ),
        );
      } else {
        await _api.setStatus(
          member['id'] as String,
          action == 'suspend'
              ? 'suspended'
              : action == 'cancelMembership'
              ? 'cancelled'
              : 'active',
        );
      }
      _refresh();
    });
    if (mounted && _error == null) await _loadMembers(reset: true);
  }

  Future<void> _exportMembers() => _run(() async {
    final rows = <Map<String, dynamic>>[];
    String? cursor;
    do {
      final page = await _api.getMembers(
        cursor: cursor,
        query: _query,
        field: _field,
        status: _status,
      );
      rows.addAll((page['members'] as List).cast<Map<String, dynamic>>());
      cursor = page['nextCursor'] as String?;
      if (rows.length > 10000) {
        throw const AdminApiException('export_too_large');
      }
      if (!mounted) return;
    } while (cursor != null);
    await MemberExcelService.export('fitness-land-members.csv', [
      'membershipNumber',
      'fullName',
      'email',
      'phoneNumber',
      'planId',
      'status',
      'startsAt',
      'expiresAt',
    ], rows);
  });
  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? '—'
        : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Widget _future(
    Future<Map<String, dynamic>> future,
    Widget Function(Map<String, dynamic>) builder,
  ) => FutureBuilder<Map<String, dynamic>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AdminStrings(context).t('service_unavailable')),
              TextButton(
                onPressed: _refresh,
                child: Text(AdminStrings(context).t('retry')),
              ),
            ],
          ),
        );
      }
      return builder(snapshot.data!);
    },
  );
  Widget _overview(AdminStrings s) => _future(
    _dashboard,
    (data) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF102B49), Color(0xFF235F97)],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                color: Color(0xFF9AC9FA),
                size: 28,
              ),
              const SizedBox(height: 20),
              Text(
                s.arabic ? 'ناديك، بنظرة واحدة' : 'Your gym, at a glance',
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                s.arabic
                    ? 'تابع الأعضاء والاشتراكات، وخلّي يومك أسهل.'
                    : 'Stay on top of members, memberships and your day.',
                style: const TextStyle(color: Color(0xFFD5E7FA), height: 1.5),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF163F68),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: _busy ? null : _addMember,
                icon: const Icon(Icons.add_rounded),
                label: Text(s.t('addMember')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          s.arabic ? 'ملخص العضويات' : 'Membership snapshot',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final minWidth = MediaQuery.textScalerOf(context).scale(150);
            final columns = ((constraints.maxWidth + 12) / (minWidth + 12))
                .floor()
                .clamp(1, 4);
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children:
                  [
                        'total',
                        'active',
                        'expired',
                        'pending',
                        'suspended',
                        'cancelled',
                      ]
                      .map(
                        (key) => SizedBox(
                          width: width,
                          child: AdminStatCard(
                            label: s.t(key),
                            value: data[key] ?? 0,
                            icon: switch (key) {
                              'total' => Icons.groups_rounded,
                              'active' => Icons.verified_outlined,
                              'expired' => Icons.event_busy_outlined,
                              'pending' => Icons.hourglass_empty_rounded,
                              'suspended' => Icons.pause_circle_outline,
                              _ => Icons.block_outlined,
                            },
                            color: key == 'active'
                                ? (Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFF7CDAB6)
                                      : const Color(0xFF147451))
                                : key == 'expired'
                                ? Theme.of(context).colorScheme.error
                                : Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      )
                      .toList(),
            );
          },
        ),
        const SizedBox(height: 24),
        for (final key in ['recent', 'expiring']) ...[
          Text(s.t(key), style: Theme.of(context).textTheme.titleLarge),
          if ((data[key] as List).isEmpty)
            AdminEmptyState(message: s.t('empty')),
          for (final member in (data[key] as List).cast<Map<String, dynamic>>())
            Card(
              child: ListTile(
                title: Text(member['fullName'].toString()),
                contentPadding: const EdgeInsets.all(16),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${member['membershipNumber']} • ${_date(member['expirationDate'] ?? member['expiresAt'])}',
                      ),
                      const SizedBox(height: 8),
                      AdminStatusBadge(status: member['status'].toString()),
                    ],
                  ),
                ),
                onTap: () => _action('view', member),
              ),
            ),
          const SizedBox(height: 20),
        ],
      ],
    ),
  );
  Widget _memberList(AdminStrings s) => ListView(
    key: const PageStorageKey('admin-members'),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.all(16),
    children: [
      AdminIntro(
        title: s.t('members'),
        subtitle: s.arabic
            ? 'كل أعضاء النادي، في مكان واحد.'
            : 'Your gym community, all in one place.',
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: FilledButton.icon(
            onPressed: _busy ? null : _addMember,
            icon: const Icon(Icons.person_add),
            label: Text(s.t('addMember')),
          ),
        ),
      ),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >= 700 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              final fieldWidth = wide
                  ? (constraints.maxWidth - 24) / 3
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: fieldWidth,
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: s.t('search'),
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onSubmitted: (_) {
                        if (!_busy) {
                          _query = _search.text;
                          _loadMembers(reset: true);
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: DropdownButtonFormField<String>(
                      initialValue: _field,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: s.arabic ? 'البحث حسب' : 'Search by',
                        border: const OutlineInputBorder(),
                      ),
                      items: ['fullName', 'email', 'membershipNumber']
                          .map(
                            (f) => DropdownMenuItem(
                              value: f,
                              child: Text(
                                s.t(f),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _busy
                          ? null
                          : (value) {
                              setState(() => _field = value!);
                              _loadMembers(reset: true);
                            },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: DropdownButtonFormField<String>(
                      initialValue: _status,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: s.t('status'),
                        border: const OutlineInputBorder(),
                      ),
                      items:
                          [
                                '',
                                'active',
                                'pending_activation',
                                'expired',
                                'suspended',
                                'cancelled',
                              ]
                              .map(
                                (f) => DropdownMenuItem(
                                  value: f,
                                  child: Text(
                                    s.t(f.isEmpty ? 'all' : f),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: _busy
                          ? null
                          : (value) {
                              setState(() => _status = value!);
                              _loadMembers(reset: true);
                            },
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(120, 48),
                    ),
                    onPressed: _busy
                        ? null
                        : () {
                            _query = _search.text;
                            _loadMembers(reset: true);
                          },
                    child: Text(s.t('search')),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(120, 48),
                    ),
                    onPressed: _busy ? null : _exportMembers,
                    icon: const Icon(Icons.download),
                    label: Text(s.t('export')),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (_members.isEmpty && !_busy) AdminEmptyState(message: s.t('empty')),
      for (final member in _members)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
            title: Text(member['fullName'].toString()),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.t('membershipNumber')}: ${member['membershipNumber']}',
                  ),
                  if (member['email'] is String &&
                      (member['email'] as String).isNotEmpty)
                    Text(member['email'] as String),
                  const SizedBox(height: 10),
                  AdminStatusBadge(status: member['status'].toString()),
                  const SizedBox(height: 8),
                  Text(
                    '${s.t('expirationDate')}: ${_date(member['expirationDate'] ?? member['expiresAt'])}',
                  ),
                ],
              ),
            ),
            onTap: () => _action('view', member),
            trailing: PopupMenuButton<String>(
              enabled: !_busy,
              onSelected: (action) => _action(action, member),
              itemBuilder: (context) => [
                for (final action in [
                  'view',
                  'edit',
                  'renew',
                  'renewalHistory',
                  if (member['status'] != 'cancelled') 'cancelMembership',
                  'delete',
                  if (member['activated'] == true) 'resetCode',
                  member['status'] == 'suspended' ||
                          member['status'] == 'cancelled'
                      ? 'restore'
                      : 'suspend',
                ])
                  PopupMenuItem(value: action, child: Text(s.t(action))),
              ],
            ),
          ),
        ),
      if (_cursor != null)
        TextButton(
          onPressed: _busy ? null : () => _loadMembers(),
          child: Text(s.t('more')),
        ),
    ],
  );
  Widget _historyList(AdminStrings s) => _future(
    _history!,
    (data) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AdminIntro(title: s.t('history'), subtitle: s.t('reportNote')),
        if ((data['imports'] as List).isEmpty)
          AdminEmptyState(message: s.t('empty')),
        for (final item
            in (data['imports'] as List).cast<Map<String, dynamic>>())
          Card(
            child: ListTile(
              title: Text(item['fileName'].toString()),
              leading: const Icon(Icons.play_circle_outline),
              onTap: _busy || _importBusy
                  ? null
                  : () => _run(() async {
                      final job = await _api.resumeImport(item['id'] as String);
                      if (!mounted) return;
                      final switchImport = await _ask(
                        AdminStrings(context).t('codeNotice'),
                      );
                      if (mounted && switchImport) {
                        setState(() {
                          _resumeJob = job;
                          _importVersion++;
                          _tab = 2;
                        });
                      }
                    }),
              subtitle: Text(
                [
                  '${_date(item['createdAt'])} • ${s.t(item['status'].toString())} • ${item['processed']}/${item['counts']['total']}',
                  if (item['resultCounts'] is Map)
                    ['imported', 'updated', 'skipped', 'invalid', 'failed']
                        .map(
                          (key) =>
                              '${s.t(key)}: ${item['resultCounts'][key] ?? 0}',
                        )
                        .join(' • '),
                ].join('\n'),
              ),
              trailing: IconButton(
                tooltip: s.t('exportReport'),
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        final report = await _api.getReport(
                          item['id'] as String,
                        );
                        await MemberExcelService.export(
                          'fitness-land-import-report.csv',
                          [
                            'row',
                            'membershipNumber',
                            'email',
                            'result',
                            'errors',
                          ],
                          (report['rows'] as List).cast<Map<String, dynamic>>(),
                        );
                      }),
                icon: const Icon(Icons.download),
              ),
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = AdminStrings(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final labels = ['dashboard', 'members', 'import', 'history', 'trainers'];
    final icons = [
      Icons.dashboard_outlined,
      Icons.people_outline,
      Icons.upload_file,
      Icons.history,
      Icons.sports,
    ];
    void select(int tab) {
      setState(() {
        _tab = tab;
        _visitedTabs.add(tab);
        if (tab == 3) _history ??= _api.getHistory();
      });
      if (tab == 1 && _members.isEmpty && !_busy) _loadMembers(reset: true);
    }

    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        cardTheme: CardThemeData(
          color: theme.colorScheme.surfaceContainerLowest,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: theme.colorScheme.surfaceContainerLow,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
          ),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            s.t('title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            PopupMenuButton<String>(
              enabled: !_busy && !_importBusy,
              tooltip: s.arabic ? 'أدوات الإدارة' : 'Admin tools',
              icon: const Icon(Icons.list_alt),
              itemBuilder: (context) => [
                PopupMenuItem(value: 'plans', child: Text(s.t('plans'))),
                PopupMenuItem(
                  value: 'announcement',
                  child: Text(s.arabic ? 'نشر إعلان' : 'Publish announcement'),
                ),
              ],
              onSelected: (value) async {
                if (value == 'plans') {
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => MembershipPlansPage(api: _api),
                    ),
                  );
                  return;
                }
                final published = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => AnnouncementDialog(api: _api),
                );
                if (context.mounted && published == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        s.arabic
                            ? 'تم نشر الإعلان.'
                            : 'Announcement published.',
                      ),
                    ),
                  );
                }
              },
            ),
            IconButton(
              tooltip: s.t('refresh'),
              onPressed: _busy
                  ? null
                  : () {
                      _refresh();
                      if (_tab == 1) _loadMembers(reset: true);
                    },
              icon: const Icon(Icons.refresh),
            ),
            PopupMenuButton<String>(
              tooltip: s.arabic ? 'الإعدادات' : 'Settings',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'language') {
                  ref
                      .read(settingsProvider.notifier)
                      .setLocale(Locale(s.arabic ? 'en' : 'ar'));
                } else if (value == 'theme') {
                  ref
                      .read(settingsProvider.notifier)
                      .setThemeMode(
                        Theme.of(context).brightness == Brightness.dark
                            ? ThemeMode.light
                            : ThemeMode.dark,
                      );
                } else if (value == 'signOut') {
                  ref.read(authRepositoryProvider).signOut();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'language',
                  child: Text(s.arabic ? 'English' : 'العربية'),
                ),
                PopupMenuItem(
                  value: 'theme',
                  child: Text(AppLocalizations.of(context).settingsTheme),
                ),
                PopupMenuItem(
                  value: 'signOut',
                  enabled: !_busy && !_importBusy,
                  child: Text(AppLocalizations.of(context).signOut),
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                MaterialBanner(
                  content: Text(s.t(_error!)),
                  actions: [
                    TextButton(
                      onPressed: () => setState(() => _error = null),
                      child: Text(s.t('cancel')),
                    ),
                  ],
                ),
              Expanded(
                child: Row(
                  children: [
                    if (wide)
                      NavigationRail(
                        selectedIndex: _tab,
                        onDestinationSelected: select,
                        labelType: NavigationRailLabelType.all,
                        destinations: List.generate(
                          labels.length,
                          (i) => NavigationRailDestination(
                            icon: Icon(icons[i]),
                            label: Text(
                              labels[i] == 'trainers'
                                  ? TrainerStrings(context).t('trainers')
                                  : s.t(labels[i]),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: IndexedStack(
                        index: _tab,
                        children: [
                          _overview(s),
                          _memberList(s),
                          MemberImportPanel(
                            key: ValueKey(_importVersion),
                            api: _api,
                            onChanged: _refresh,
                            initialJob: _resumeJob,
                            onBusy: (busy) {
                              if (mounted) setState(() => _importBusy = busy);
                            },
                          ),
                          if (_visitedTabs.contains(3))
                            _historyList(s)
                          else
                            const SizedBox.shrink(),
                          if (_visitedTabs.contains(4))
                            AdminTrainersPanel(api: _api)
                          else
                            const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                labelBehavior:
                    NavigationDestinationLabelBehavior.onlyShowSelected,
                onDestinationSelected: select,
                destinations: List.generate(
                  labels.length,
                  (i) => NavigationDestination(
                    icon: Icon(icons[i]),
                    label: labels[i] == 'trainers'
                        ? TrainerStrings(context).t('trainers')
                        : s.t(labels[i]),
                  ),
                ),
              ),
      ),
    );
  }
}
