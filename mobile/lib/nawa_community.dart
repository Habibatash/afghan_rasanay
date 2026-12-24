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

Widget _intro(BuildContext context, IconData icon, String title, String text, [Widget? action]) => Card(
      elevation: 0,
      shape: _cardShape(context),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          CircleAvatar(radius: 24, backgroundColor: _blue.withOpacity(.12), child: Icon(icon, color: _blue)),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, height: 1.5)),
          if (action != null) ...[const SizedBox(height: 12), action],
        ]),
      ),
    );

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
    Widget pick<T>(String label, T value, Map<T, String> items, ValueChanged<T?> onChanged) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<T>(
            value: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value))],
            onChanged: onChanged,
          ),
        );
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(sheet).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            pick<String>(_l('ډول', 'نوع', 'Type'), type, _types(), (v) => type = v!),
            pick<String>(_l('ولایت', 'ولایت', 'Province'), place, {for (final k in _places.keys) k: _place(k)}, (v) => place = v!),
            pick<int>(_l('موده', 'مدت', 'Duration'), days, {for (final d in const [7, 14, 30]) d: '$d ${_l('ورځې', 'روز', 'days')}'}, (v) => days = v!),
            TextField(maxLength: 120, onChanged: (v) => title = v, decoration: InputDecoration(labelText: _l('سرلیک', 'عنوان', 'Title'))),
            TextField(maxLength: 1000, minLines: 3, maxLines: 5, onChanged: (v) => body = v, decoration: InputDecoration(labelText: _l('تفصیل (د کور پته مه لیکئ)', 'جزئیات (آدرس خانه ننویسید)', 'Details (no home address)'))),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: _blue), onPressed: () => Navigator.pop(sheet, true), child: Text(_l('خپور کړئ', 'نشر', 'Publish'))),
          ]),
        ),
      ),
    );
    if (ok == true) await _act('exCreate', {'type': type, 'place': place, 'days': days, 'title': title, 'body': body});
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _intro(context, Icons.handshake_outlined, _l('تبادله', 'تبادله', 'Exchange'), _l('مرسته وغواړئ یا یې وړاندې کړئ.', 'کمک بخواهید یا پیشنهاد دهید.', 'Ask for help or offer it.'), FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _blue, shape: const StadiumBorder()), onPressed: _create, icon: const Icon(Icons.add), label: Text(_l('نوی کارت', 'کارت تازه', 'New card')))),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in {'': _l('ټول', 'همه', 'All'), ..._types()}.entries)
                Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) { _type = e.key; _load(); })),
            ]),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (!_busy && _cards.isEmpty) _intro(context, Icons.inbox_outlined, _l('لا کارت نشته', 'هنوز کارتی نیست', 'No cards yet'), _l('لومړی کارت تاسو خپور کړئ.', 'اولین کارت را شما نشر کنید.', 'Publish the first one.')),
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
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
        _intro(context, Icons.hourglass_bottom_rounded, _l('ورکېدونکي پوسټونه', 'پست‌های محوشونده', 'Fading posts'), _l('یوازې تاسو به پټ پوسټونه وینئ. پخوانۍ سکرین‌شاټونه او شریک شوې کاپۍ پاتې کېږي.', 'پست‌های پنهان را فقط شما می‌بینید. اسکرین‌شات‌ها و کاپی‌های قبلی باقی می‌مانند.', 'Only you will see hidden posts. Screenshots and earlier shares still exist.')),
        const SizedBox(height: 8),
        for (final d in const [0, 7, 30])
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _days == d ? _blue : Theme.of(context).dividerColor, width: _days == d ? 2 : 1),
            ),
            child: ListTile(
              enabled: _ready,
              onTap: () => _run({'days': d}),
              title: Text(d == 0 ? _l('بند', 'خاموش', 'Off') : '$d ${_l('ورځې وروسته', 'روز بعد', 'days')}', style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: Icon(_days == d ? Icons.check_circle : Icons.circle_outlined, color: _days == d ? _blue : null),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.tonal(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: const StadiumBorder()),
          onPressed: _ready ? _toggleOld : null,
          child: Text(_hidden ? _l('پخواني پوسټونه بیا ښکاره کړئ', 'نمایش دوبارهٔ پست‌های قدیمی', 'Show old posts again') : _l('اوسني ټول پوسټونه پټ کړئ', 'پنهان‌کردن همهٔ پست‌های فعلی', 'Hide all my current posts'), textAlign: TextAlign.center),
        ),
      ]);
}
