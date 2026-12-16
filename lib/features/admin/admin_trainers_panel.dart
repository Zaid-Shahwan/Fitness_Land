import 'package:flutter/material.dart';
import '../../services/firebase/admin_api_service.dart';
import '../trainer/trainer_strings.dart';

class AdminTrainersPanel extends StatefulWidget {
  const AdminTrainersPanel({super.key, required this.api});
  final AdminApiService api;
  @override
  State<AdminTrainersPanel> createState() => _AdminTrainersPanelState();
}

class _AdminTrainersPanelState extends State<AdminTrainersPanel> {
  final _search = TextEditingController();
  final List<Map<String, dynamic>> _trainers = [];
  String? _cursor, _error;
  String _query = '';
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.getTrainers(
        query: _query,
        cursor: reset ? null : _cursor,
      );
      if (!mounted) return;
      setState(() {
        if (reset) _trainers.clear();
        _trainers.addAll(
          (result['trainers'] as List).cast<Map<String, dynamic>>(),
        );
        _cursor = result['nextCursor'] as String?;
      });
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.code);
    } catch (_) {
      if (mounted) setState(() => _error = 'service_unavailable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateTrainerDialog(api: widget.api),
    );
    if (!mounted || created == null) return;
    await _load(reset: true);
    if (mounted) await _details(created);
  }

  Future<void> _details(Map<String, dynamic> trainer) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _TrainerDetails(api: widget.api, trainer: trainer),
    );
    if (mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerStrings(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              s.t('trainers'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.person_add_alt),
              label: Text(s.t('create')),
            ),
            IconButton(
              onPressed: _busy ? null : () => _load(reset: true),
              tooltip: s.t('refresh'),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          enabled: !_busy,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: s.t('search'),
            counterText: '',
            suffixIcon: IconButton(
              tooltip: s.t('search'),
              onPressed: _busy
                  ? null
                  : () {
                      _query = _search.text.trim();
                      _load(reset: true);
                    },
              icon: const Icon(Icons.search),
            ),
          ),
          onSubmitted: (_) {
            _query = _search.text.trim();
            _load(reset: true);
          },
        ),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) ...[
          Text(s.t(_error!)),
          TextButton(
            onPressed: () => _load(reset: true),
            child: Text(s.t('retry')),
          ),
        ],
        if (!_busy && _trainers.isEmpty && _error == null)
          Padding(padding: const EdgeInsets.all(24), child: Text(s.t('empty'))),
        for (final t in _trainers)
          Card(
            child: ListTile(
              onTap: _busy ? null : () => _details(t),
              title: Text(t['fullName'] as String),
              subtitle: Text('${t['email']}\n${s.t(t['status'] as String)}'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        if (_cursor != null)
          TextButton(
            onPressed: _busy ? null : () => _load(),
            child: Text(s.t('more')),
          ),
      ],
    );
  }
}

class _CreateTrainerDialog extends StatefulWidget {
  const _CreateTrainerDialog({required this.api});
  final AdminApiService api;
  @override
  State<_CreateTrainerDialog> createState() => _CreateTrainerDialogState();
}

class _CreateTrainerDialogState extends State<_CreateTrainerDialog> {
  final _name = TextEditingController(), _email = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim(), email = _email.text.trim();
    if (name.length < 2 ||
        name.length > 100 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'required');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.createTrainer(name, email);
      final t = result['trainer'] as Map<String, dynamic>;
      if (!mounted) return;
      final locale = Localizations.localeOf(context).languageCode;
      // Creation is already durable. Delivery failure is shown in details, not rolled back.
      try {
        await widget.api.sendTrainerSetup(t['uid'] as String, locale);
        t['deliveryMessage'] = 'sent';
      } on AdminApiException catch (e) {
        t['deliveryError'] = e.code;
      } catch (_) {
        t['deliveryError'] = 'setup_email_unavailable';
      }
      if (mounted) Navigator.pop(context, t);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.code);
    } catch (_) {
      if (mounted) setState(() => _error = 'service_unavailable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerStrings(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(s.t('create')),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.t('setupNote')),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                enabled: !_busy,
                maxLength: 100,
                decoration: InputDecoration(labelText: s.t('name')),
              ),
              TextField(
                controller: _email,
                enabled: !_busy,
                maxLength: 254,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(labelText: s.t('email')),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null) Text(s.t(_error!)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(s.t('create')),
          ),
        ],
      ),
    );
  }
}

class _TrainerDetails extends StatefulWidget {
  const _TrainerDetails({required this.api, required this.trainer});
  final AdminApiService api;
  final Map<String, dynamic> trainer;
  @override
  State<_TrainerDetails> createState() => _TrainerDetailsState();
}

class _TrainerDetailsState extends State<_TrainerDetails> {
  late Map<String, dynamic> _trainer;
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _trainer = widget.trainer;
    _message =
        _trainer['deliveryError'] as String? ??
        _trainer['deliveryMessage'] as String?;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _message = e.code);
    } catch (_) {
      if (mounted) setState(() => _message = 'service_unavailable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change() async {
    final active = _trainer['managementPending'] == true
        ? _trainer['desiredActive'] == true
        : _trainer['isActive'] != true;
    final s = TrainerStrings(context);
    if (!active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(s.t('confirmDisable')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(s.t('confirm')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _run(() async {
      final result = await widget.api.setTrainerActive(
        _trainer['uid'] as String,
        active,
      );
      if (mounted) {
        setState(() => _trainer = result['trainer'] as Map<String, dynamic>);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerStrings(context);
    return AlertDialog(
      title: Text(s.t('details')),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _trainer['fullName'] as String,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(_trainer['email'] as String),
            const SizedBox(height: 12),
            Text(s.t(_trainer['status'] as String)),
            Text(
              '${s.t('verified')}: ${s.t(_trainer['emailVerified'] == true ? 'yes' : 'no')}',
            ),
            Text('${s.t('createdAt')}: ${_trainer['createdAt'] ?? '—'}'),
            Text('${s.t('lastSignIn')}: ${_trainer['lastSignInAt'] ?? '—'}'),
            Text(s.t('pendingNote')),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Text(s.t(_message!)),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await widget.api.sendTrainerSetup(
                        _trainer['uid'] as String,
                        s.ar ? 'ar' : 'en',
                      );
                      if (mounted) setState(() => _message = 'sent');
                    }),
              child: Text(s.t('send')),
            ),
            OutlinedButton(
              onPressed: _busy ? null : _change,
              child: Text(
                s.t(
                  _trainer['managementPending'] == true
                      ? 'resume'
                      : _trainer['isActive'] == true
                      ? 'deactivate'
                      : 'activate',
                ),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      final r = await widget.api.getTrainer(
                        _trainer['uid'] as String,
                      );
                      if (mounted) {
                        setState(
                          () => _trainer = r['trainer'] as Map<String, dynamic>,
                        );
                      }
                    }),
              child: Text(s.t('refresh')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(s.t('cancel')),
        ),
      ],
    );
  }
}
