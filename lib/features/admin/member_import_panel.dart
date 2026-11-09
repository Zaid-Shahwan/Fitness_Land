import 'package:flutter/material.dart';
import '../../services/firebase/admin_api_service.dart';
import 'admin_strings.dart';
import 'member_excel_service.dart';

class MemberImportPanel extends StatefulWidget {
  const MemberImportPanel({
    super.key,
    required this.api,
    required this.onChanged,
    this.initialJob,
    this.onBusy,
  });
  final AdminApiService api;
  final VoidCallback onChanged;
  final Map<String, dynamic>? initialJob;
  final ValueChanged<bool>? onBusy;
  @override
  State<MemberImportPanel> createState() => _MemberImportPanelState();
}

class _MemberImportPanelState extends State<MemberImportPanel> {
  Map<String, dynamic>? _upload, _preview;
  String? _sheet, _error;
  final _mapping = <String, int>{};
  final _results = <int, Map<String, dynamic>>{};
  bool _busy = false, _update = false, _confirmed = false, _complete = false;
  int _processed = 0, _page = 0;
  @override
  void initState() {
    super.initState();
    final job = widget.initialJob;
    if (job != null) {
      _preview = job;
      _confirmed = job['confirmed'] == true;
      _complete = job['complete'] == true;
      _update = job['updateExisting'] == true;
      _processed = job['processed'] as int;
      for (final row
          in (job['results'] as List? ?? []).cast<Map<String, dynamic>>()) {
        _results[row['row'] as int] = row;
      }
    }
  }

  static const _fields = [
    'membershipNumber',
    'fullName',
    'email',
    'phoneNumber',
    'planId',
    'startDate',
    'expirationDate',
    'status',
    'memberCategory',
  ];
  static const _required = [
    'membershipNumber',
    'fullName',
    'startDate',
    'expirationDate',
  ];
  List<Map<String, dynamic>> get _sheets =>
      (_upload?['sheets'] as List? ?? []).cast<Map<String, dynamic>>();
  Map<String, dynamic>? get _selected =>
      _sheets.where((s) => s['name'] == _sheet).firstOrNull;
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    widget.onBusy?.call(true);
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
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusy?.call(false);
      }
    }
  }

  Future<void> _pick() => _run(() async {
    final file = await MemberExcelService.pick();
    if (file == null) return;
    final upload = await widget.api.upload(file.name, file.bytes);
    if (!mounted) return;
    setState(() {
      _upload = upload;
      _sheet = (upload['sheets'] as List).first['name'] as String;
      _mapping.clear();
      final headers = (upload['sheets'] as List).first['headers'] as List;
      for (var i = 0; i < headers.length; i++) {
        if (_fields.contains(headers[i])) _mapping[headers[i] as String] = i;
      }
      _update = false;
      _preview = null;
      _results.clear();
      _confirmed = false;
      _complete = false;
      _processed = 0;
      _page = 0;
    });
  });
  Future<void> _previewImport() => _run(() async {
    if (!_required.every(_mapping.containsKey) ||
        _mapping.values.toSet().length != _mapping.length) {
      throw const AdminApiException('invalid_mapping');
    }
    final preview = await widget.api.preview(
      _upload!['uploadId'] as String,
      _sheet!,
      _mapping,
    );
    if (mounted) {
      setState(() {
        _preview = preview;
        _page = 0;
      });
    }
  });
  Future<void> _confirm() async {
    final s = AdminStrings(context);
    if (!_confirmed) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.t('confirmImport')),
          scrollable: true,
          content: Text(
            '${['total', 'create', 'existing', 'invalid'].map((key) => '${s.t(key)}: ${_preview!["counts"][key]}').join("\n")}\n\n${_update ? s.t('updateNotice') : s.t('skipExisting')}\n\n${s.t('codeNotice')}',
          ),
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
      );
      if (agreed != true || !mounted) return;
      setState(() => _confirmed = true);
    }
    await _run(() async {
      while (!_complete && mounted) {
        final chunk = await widget.api.confirmImport(
          _preview!['importId'] as String,
          _update,
        );
        if (!mounted) return;
        setState(() {
          for (final row
              in (chunk['results'] as List).cast<Map<String, dynamic>>()) {
            final number = row['row'] as int;
            _results[number] = {...?_results[number], ...row};
          }
          _processed = chunk['processed'] as int;
          _complete = chunk['complete'] == true;
        });
      }
      final report = await widget.api.getReport(
        _preview!['importId'] as String,
      );
      if (!mounted) return;
      setState(() {
        for (final row
            in (report['rows'] as List).cast<Map<String, dynamic>>()) {
          final number = row['row'] as int;
          _results[number] = {...?_results[number], ...row};
        }
      });
      widget.onChanged();
    });
  }

  Future<void> _export() => _run(() async {
    await MemberExcelService.export('fitness-land-import-report.csv', [
      'row',
      'membershipNumber',
      'email',
      'result',
      'errors',
    ], _results.values.toList());
  });

  @override
  Widget build(BuildContext context) {
    final s = AdminStrings(context);
    final headers = (_selected?['headers'] as List? ?? [])
        .map((v) => v.toString())
        .toList();
    final rows = _confirmed
        ? _results.values.toList()
        : (_preview?['rows'] as List? ?? []).cast<Map<String, dynamic>>();
    final visible = rows.skip(_page * 20).take(20).toList();
    return PopScope(
      canPop: !_busy,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(s.t('import'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(s.t('limits')),
          const SizedBox(height: 16),
          if (_upload == null && _preview == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.upload_file),
                label: Text(s.t('pick')),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                s.t(_error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_busy) const LinearProgressIndicator(),
          if (_upload != null && _preview == null) ...[
            Text(_upload!['fileName'] as String),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _sheet,
              decoration: InputDecoration(labelText: s.t('worksheet')),
              items: _sheets
                  .map(
                    (sheet) => DropdownMenuItem(
                      value: sheet['name'] as String,
                      child: Text(sheet['name'] as String),
                    ),
                  )
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                      _sheet = value;
                      _mapping.clear();
                    }),
            ),
            const SizedBox(height: 16),
            Text(s.t('mapping'), style: Theme.of(context).textTheme.titleLarge),
            for (final field in _fields)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: DropdownButtonFormField<int>(
                  key: ValueKey('$_sheet-$field-${_mapping[field]}'),
                  initialValue: _mapping[field] ?? -1,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText:
                        '${s.t(field)}${_required.contains(field) ? ' *' : ''}',
                  ),
                  items: [
                    DropdownMenuItem(value: -1, child: Text(s.t('unmapped'))),
                    for (var i = 0; i < headers.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          '${i + 1}. ${headers[i]}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() {
                          if (value == null || value < 0) {
                            _mapping.remove(field);
                          } else {
                            _mapping[field] = value;
                          }
                        }),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: headers
                    .map((h) => DataColumn(label: Text(h)))
                    .toList(),
                rows: (_selected?['sample'] as List? ?? [])
                    .map(
                      (row) => DataRow(
                        cells: List.generate(
                          headers.length,
                          (i) => DataCell(
                            Text(
                              i < (row as List).length ? row[i].toString() : '',
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _previewImport,
              child: Text(s.t('preview')),
            ),
          ],
          if (_preview != null) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: ['total', 'create', 'existing', 'invalid']
                  .map(
                    (key) => Chip(
                      label: Text('${s.t(key)}: ${_preview!['counts'][key]}'),
                    ),
                  )
                  .toList(),
            ),
            if (!_confirmed) ...[
              Text(s.t('previewOnly')),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        final rows = (_preview!['rows'] as List)
                            .cast<Map<String, dynamic>>();
                        await MemberExcelService.export(
                          'fitness-land-preview.csv',
                          [
                            'row',
                            'membershipNumber',
                            'fullName',
                            'action',
                            'errors',
                          ],
                          rows
                              .map(
                                (row) => <String, dynamic>{
                                  ...row,
                                  ...row['data'] as Map<String, dynamic>,
                                },
                              )
                              .toList(),
                        );
                      }),
                child: Text(s.t('exportReport')),
              ),
              TextButton(
                onPressed: _busy || _upload == null
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _update = false;
                      }),
                child: Text(s.t('mapping')),
              ),
              CheckboxListTile(
                value: _update,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _update = value ?? false),
                title: Text(s.t('updateExisting')),
              ),
            ],
            if (_confirmed) ...[
              Text(s.t(_complete ? 'complete' : 'running')),
              Text(
                '${s.t('processed')}: $_processed / ${_preview!['counts']['total']}',
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _export(),
                child: Text(s.t('exportReport')),
              ),
              Wrap(
                spacing: 8,
                children: ['imported', 'updated', 'skipped', 'invalid', 'failed']
                    .map(
                      (key) => Chip(
                        label: Text(
                          '${s.t(key)}: ${_results.values.where((r) => r['result'] == key).length}',
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (!_complete)
              FilledButton(
                onPressed: _busy ? null : _confirm,
                child: Text(s.t(_confirmed ? 'resume' : 'confirmImport')),
              ),
            const SizedBox(height: 12),
            for (final row in visible)
              Card(
                child: ListTile(
                  title: Text(
                    '${s.t('row')} ${row['row']} • ${(row['data'] as Map?)?['membershipNumber'] ?? row['membershipNumber']}',
                  ),
                  subtitle: Text(
                    '${(row['data'] as Map?)?['fullName'] ?? ''} ${(row['data'] as Map?)?['email'] ?? row['email'] ?? ''}\n${s.t((row['result'] ?? row['action']).toString())}\n${(row['errors'] as List).map((e) => s.t(e.toString())).join('\n')}',
                  ),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _page == 0 ? null : () => setState(() => _page--),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  '${_page + 1} / ${(rows.length / 20).ceil().clamp(1, 1000)}',
                ),
                IconButton(
                  onPressed: (_page + 1) * 20 >= rows.length
                      ? null
                      : () => setState(() => _page++),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
          if (_upload != null || _preview != null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (_confirmed) {
                        final discard = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(s.t('newImport')),
                            content: Text(s.t('codeNotice')),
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
                        );
                        if (discard != true || !mounted) return;
                      }
                      setState(() {
                        _upload = null;
                        _update = false;
                        _preview = null;
                        _results.clear();
                        _confirmed = false;
                        _complete = false;
                        _processed = 0;
                        _page = 0;
                      });
                    },
              child: Text(s.t('newImport')),
            ),
        ],
      ),
    );
  }
}
