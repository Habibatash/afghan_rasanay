import 'package:flutter/material.dart';

import 'api_client.dart';
import 'app_utils.dart' show AppLanguage;

String _l(String ps, String fa, String en) => AppLanguage.current == 'fa' ? fa : AppLanguage.current == 'en' ? en : ps;

const _blue = Color(0xFF0088FF);

Map<String, String> _types() => {
      'need': _l('مرسته غواړم', 'کمک می‌خواهم', 'Need help'),
      'offer': _l('مرسته کولای شم', 'کمک می‌کنم', 'Can help'),
      'service': _l('خدمت', 'خدمت', 'Service'),
      'opportunity': _l('فرصت', 'فرصت', 'Opportunity'),
      'lostfound': _l('ورک او موندل شوي', 'گمشده و پیدا', 'Lost & found'),
      'announce': _l('اعلان', 'اعلان', 'Announcement'),
    };

Map<String, String> _states() => {
      'open': _l('پرانیستی', 'باز', 'Open'),
      'matched': _l('وصل شوی', 'وصل‌شده', 'Matched'),
      'resolved': _l('حل شوی', 'حل‌شده', 'Resolved'),
    };

void _fail(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent), const SizedBox(width: 8), Expanded(child: Text('$error'))]),
  ));
}

ShapeBorder _cardShape(BuildContext context) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Theme.of(context).dividerColor));

class NawaExchangeTab extends StatefulWidget {
  const NawaExchangeTab({super.key, required this.api});
  final RasanayApi api;
  @override
  State<NawaExchangeTab> createState() => _NawaExchangeTabState();
}

class _NawaExchangeTabState extends State<NawaExchangeTab> {
  final List<Map<String, dynamic>> _cards = [];
  Map<String, dynamic> _places = {};
  String _type = '';
  bool _more = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _place(String key) => AppLanguage.current == 'en' ? key : '${_places[key] ?? key}';

  Future<void> _load({bool append = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final dynamic r = await widget.api.get('exList', {'type': _type, 'before': append && _cards.isNotEmpty ? '${_cards.last['id']}' : ''});
      if (!append) _cards.clear();
      _cards.addAll([for (final x in r['cards'] as List) Map<String, dynamic>.from(x as Map)]);
      _places = Map<String, dynamic>.from(r['places'] as Map);
      _more = r['more'] == true;
    } catch (e) {
      if (mounted) _fail(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _act(String route, Map<String, dynamic> data) async {
    try {
      await widget.api.send(route, data);
      await _load();
    } catch (e) {
      if (mounted) _fail(context, e);
    }
  }

  Future<void> _create() async {
    if (_places.isEmpty) return;
    var type = 'need';
    var place = 'Kabul';
    var days = 30;
    var title = '';
    var body = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, set) => AlertDialog(
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButton<String>(isExpanded: true, value: type, items: [for (final e in _types().entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => set(() => type = v!)),
              DropdownButton<String>(isExpanded: true, value: place, items: [for (final k in _places.keys) DropdownMenuItem(value: k, child: Text(_place(k)))], onChanged: (v) => set(() => place = v!)),
              DropdownButton<int>(isExpanded: true, value: days, items: [for (final d in const [7, 14, 30]) DropdownMenuItem(value: d, child: Text('$d ${_l('ورځې', 'روز', 'days')}'))], onChanged: (v) => set(() => days = v!)),
              TextField(maxLength: 120, onChanged: (v) => title = v, decoration: InputDecoration(labelText: _l('سرلیک', 'عنوان', 'Title'))),
              TextField(maxLength: 1000, maxLines: 4, onChanged: (v) => body = v, decoration: InputDecoration(labelText: _l('تفصیل (د کور پته مه لیکئ)', 'جزئیات (آدرس خانه ننویسید)', 'Details (no home address)'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(_l('لغوه', 'لغو', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(_l('خپور کړئ', 'نشر', 'Publish'))),
          ],
        ),
      ),
    );
    if (ok == true) await _act('exCreate', {'type': type, 'place': place, 'days': days, 'title': title, 'body': body});
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _blue), onPressed: _create, icon: const Icon(Icons.add), label: Text(_l('نوی کارت', 'کارت تازه', 'New card'))),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in {'': _l('ټول', 'همه', 'All'), ..._types()}.entries)
                Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) { _type = e.key; _load(); })),
            ]),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (!_busy && _cards.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Text(_l('لا کارت نشته.', 'هنوز کارتی نیست.', 'No cards yet.'), textAlign: TextAlign.center)),
          for (final c in _cards)
            Card(
              elevation: 0,
              shape: _cardShape(context),
              child: ListTile(
                title: Text('${c['title']}'),
                subtitle: Text('${c['body']}\n${_types()[c['type']] ?? ''} · ${_place('${c['place']}')} · ${_states()[c['status']] ?? ''} · @${c['handle']}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    final id = int.parse('${c['id']}');
                    if (v == 'exReport' || v == 'exDelete') {
                      _act(v, {'id': id});
                    } else {
                      _act('exStatus', {'id': id, 'status': v});
                    }
                  },
                  itemBuilder: (_) => '${c['own']}' == '1'
                      ? [
                          for (final e in _states().entries) PopupMenuItem(value: e.key, child: Text(e.value)),
                          PopupMenuItem(value: 'exDelete', child: Text(_l('ړنګول', 'حذف', 'Delete'))),
                        ]
                      : [PopupMenuItem(value: 'exReport', child: Text(_l('راپور', 'گزارش', 'Report')))],
                ),
              ),
            ),
          if (_more) TextButton(onPressed: () => _load(append: true), child: Text(_l('نور', 'بیشتر', 'More'))),
        ]),
      );
}

class NawaFadingTab extends StatefulWidget {
  const NawaFadingTab({super.key, required this.api});
  final RasanayApi api;
  @override
  State<NawaFadingTab> createState() => _NawaFadingTabState();
}

class _NawaFadingTabState extends State<NawaFadingTab> {
  int _days = 0;
  bool _hidden = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run([Map<String, dynamic>? change]) async {
    try {
      if (change != null) await widget.api.send('fadeSet', change);
      final dynamic r = await widget.api.get('fadeGet');
      _days = int.tryParse('${r['fade']['days']}') ?? 0;
      _hidden = (int.tryParse('${r['fade']['hide_before']}') ?? 0) > 0;
      _ready = true;
    } catch (e) {
      if (mounted) _fail(context, e);
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleOld() async {
    if (!_hidden) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(_l('اوسني ټول پوسټونه به یوازې تاسو ته ښکاري.', 'همهٔ پست‌های فعلی فقط برای شما دیده می‌شود.', 'All your current posts will be visible only to you.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(_l('لغوه', 'لغو', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(_l('پټ کړئ', 'پنهان', 'Hide'))),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _run({'hide_old': _hidden ? 0 : 1});
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          elevation: 0,
          shape: _cardShape(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_l('یوازې تاسو به پټ پوسټونه وینئ. پخوانۍ سکرین‌شاټونه او شریک شوې کاپۍ پاتې کېږي.', 'پست‌های پنهان را فقط شما می‌بینید. اسکرین‌شات‌ها و کاپی‌های قبلی باقی می‌مانند.', 'Only you will see hidden posts. Screenshots and earlier shares still exist.')),
          ),
        ),
        for (final d in const [0, 7, 30])
          RadioListTile<int>(
            value: d,
            groupValue: _days,
            onChanged: _ready ? (v) => _run({'days': v}) : null,
            title: Text(d == 0 ? _l('بند', 'خاموش', 'Off') : '$d ${_l('ورځې وروسته', 'روز بعد', 'days')}'),
          ),
        OutlinedButton(
          onPressed: _ready ? _toggleOld : null,
          child: Text(_hidden ? _l('پخواني پوسټونه بیا ښکاره کړئ', 'نمایش دوبارهٔ پست‌های قدیمی', 'Show old posts again') : _l('اوسني ټول پوسټونه پټ کړئ', 'پنهان‌کردن همهٔ پست‌های فعلی', 'Hide all my current posts')),
        ),
      ]);
}
