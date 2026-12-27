import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';
import 'app_utils.dart' show AppLanguage, tr;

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



void _fail(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent), const SizedBox(width: 8), Expanded(child: Text('$error'))]),
  ));
}

ShapeBorder _cardShape(BuildContext context) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Theme.of(context).dividerColor));


class NawaAuthorHeader extends StatelessWidget {
  const NawaAuthorHeader({super.key, required this.author, this.timestamp, this.subtitle});
  final Map<String, dynamic>? author;
  final int? timestamp;
  final String? subtitle;
  @override
  Widget build(BuildContext context) {
    final a = author ?? const <String, dynamic>{};
    final tier = '${a['verified_tier'] ?? 'none'}'.toLowerCase();
    final square = tier == 'gold' || tier == 'gray';
    final handle = '${a['h'] ?? a['handle'] ?? ''}';
    final avatar = '${a['avatar'] ?? ''}';
    final logo = '${a['organization_logo'] ?? a['organization_parent_logo'] ?? ''}';
    final stamp = timestamp == null || timestamp! <= 0 ? '' : DateTime.fromMillisecondsSinceEpoch(timestamp!, isUtc: true).toLocal().toString().substring(0, 16);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: handle.isEmpty ? null : () => launchUrl(Uri.parse('https://afghanrasanay.kesug.com/${Uri.encodeComponent(handle)}'), mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(square ? 7 : 22),
            child: Container(
              width: 40, height: 40,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              alignment: Alignment.center,
              child: avatar.startsWith('http')
                  ? Image.network(avatar, width: 40, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person_outline))
                  : const Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${a['n'] ?? a['name'] ?? 'Nawa user'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
              if (tier != 'none') ...[const SizedBox(width: 4), const Icon(Icons.verified, color: _blue, size: 16)],
              if (logo.startsWith('http')) ...[const SizedBox(width: 4), ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.network(logo, width: 18, height: 18, fit: BoxFit.cover))]
              else if ('${a['mini_badge'] ?? ''}' == 'staff') ...[const SizedBox(width: 4), ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.asset('assets/nawa_logo.png', width: 18, height: 18, fit: BoxFit.contain))],
            ]),
            Text('@$handle${stamp.isNotEmpty ? ' · $stamp' : ''}${subtitle == null || subtitle!.isEmpty ? '' : ' · $subtitle'}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
        ]),
      ),
    );
  }
}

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
  const NawaExchangeTab({super.key, required this.api, required this.canManage});
  final RasanayApi api;
  final bool canManage;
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
    if (!widget.canManage && const {'exCreate', 'exEdit', 'exStatus', 'exDelete'}.contains(route)) return;
    try {
      await widget.api.send(route, data);
      await _load();
    } catch (e) {
      if (mounted) _fail(context, e);
    }
  }

  Future<void> _create() async {
    if (!widget.canManage || _places.isEmpty) return;
    var type = 'need';
    var place = 'Kabul';
    var days = 30;
    var title = '';
    var body = '';
    var contactMethod = 'dm'; var contactPrivacy = 'dm_only'; var contactValue = '';
    final imageData = <String>[];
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
            DropdownButtonFormField<String>(value: contactMethod, decoration: InputDecoration(labelText: _l('د اړیکې طریقه', 'روش تماس', 'Contact method')), items: [DropdownMenuItem(value: 'dm', child: Text(_l('د نوا پیغام (اصلي)', 'پیام نوا (پیش‌فرض)', 'In-app DM (default)'))), const DropdownMenuItem(value: 'phone', child: Text('Phone')), const DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp'))], onChanged: (v) => contactMethod = v ?? 'dm'),
            TextField(enabled: contactMethod != 'dm', keyboardType: TextInputType.phone, onChanged: (v) => contactValue = v, decoration: InputDecoration(labelText: _l('شمېره (اختیاري)', 'شماره (اختیاری)', 'Phone / WhatsApp number (optional)'))),
            DropdownButtonFormField<String>(value: contactPrivacy, decoration: InputDecoration(labelText: _l('د شمېره محرمیت', 'حریم خصوصی شماره', 'Number privacy')), items: [DropdownMenuItem(value: 'everyone', child: Text(_l('ټول', 'همه', 'Everyone'))), DropdownMenuItem(value: 'logged_in', child: Text(_l('ننوتلي کارنان', 'کاربران واردشده', 'Logged-in users'))), DropdownMenuItem(value: 'dm_only', child: Text(_l('یوازې د پیغام له لارې', 'فقط از راه پیام', 'DM only')))], onChanged: (v) => contactPrivacy = v ?? 'dm_only'),
            OutlinedButton.icon(onPressed: () async { final picked = await ImagePicker().pickMultiImage(imageQuality: 72, maxWidth: 1200, maxHeight: 1200); for (final file in picked.take(3 - imageData.length)) { final bytes = await file.readAsBytes(); if (bytes.length > 650000) { if (context.mounted) _fail(context, _l('انځور ډېر لوی دی؛ کوچنی یې کړئ.', 'تصویر بزرگ است؛ کوچک‌تر کنید.', 'Image too large; choose a smaller one.')); continue; } imageData.add('data:image/jpeg;base64,${base64Encode(bytes)}'); } }, icon: const Icon(Icons.photo_library_outlined), label: Text(_l('تر درې انځورونه ورزیات کړئ', 'افزودن حداکثر سه تصویر', 'Add up to 3 photos'))),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: _blue), onPressed: () => Navigator.pop(sheet, true), child: Text(_l('خپور کړئ', 'نشر', 'Publish'))),
          ]),
        ),
      ),
    );
    if (ok == true) await _act('exCreate', {'type': type, 'place': place, 'days': days, 'title': title, 'body': body, 'contact_method': contactMethod, 'contact_privacy': contactPrivacy, 'contact_value': contactValue, 'images': imageData});
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _intro(context, Icons.handshake_outlined, _l('تبادله', 'تبادله', 'Exchange'), _l('مرسته وغواړئ یا یې وړاندې کړئ.', 'کمک بخواهید یا پیشنهاد دهید.', 'Ask for help or offer it.'), widget.canManage
              ? FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _blue, shape: const StadiumBorder()), onPressed: _create, icon: const Icon(Icons.add), label: Text(_l('نوی کارت', 'کارت تازه', 'New card')))
              : Text(tr('د کارتونو لیدل شوني دي؛ جوړول او مدیریت فعال Gold/Gray یا د نوا کارکوونکي حساب ته اړتیا لري.'))),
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
              child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                NawaAuthorHeader(author: c['author'] is Map ? Map<String, dynamic>.from(c['author'] as Map) : null, timestamp: int.tryParse('${c['created'] ?? 0}'), subtitle: _place('${c['place']}')),
                Text('${c['title']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                Text('${c['body']}', textDirection: AppLanguage.direction),
                Wrap(spacing: 6, children: [
                  Chip(label: Text(_types()[c['type']] ?? '${c['type']}')),
                  Chip(label: Text(c['status_label'] == 'expired' ? _l('پای ته رسېدلی', 'منقضی', 'Expired') : c['status_label'] == 'completed' ? _l('بشپړ شوی', 'تکمیل شده', 'Completed') : _l('فعال', 'فعال', 'Active'))),
                ]),
                if (c['images'] is List && (c['images'] as List).isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final url in (c['images'] as List).take(3))
                        InkWell(
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (dc) => Dialog(
                              child: InteractiveViewer(
                                child: Image.network(
                                  '$url',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              '$url',
                              width: 108,
                              height: 108,
                              fit: BoxFit.cover,
                              loadingBuilder: (ctx, child, progress) =>
                                  progress == null
                                      ? child
                                      : Container(
                                          width: 108,
                                          height: 108,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surfaceContainerHighest,
                                          child: const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        ),
                            ),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _blue), onPressed: () async {
                  final method = '${c['contact_method'] ?? 'dm'}'; final value = '${c['contact_value'] ?? ''}';
                  if (c['contact_visible'] == true && value.isNotEmpty && (method == 'phone' || method == 'whatsapp')) {
                    final uri = method == 'phone' ? Uri(scheme: 'tel', path: value) : Uri.parse('https://wa.me/${value.replaceAll(RegExp(r'[^0-9]'), '')}');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } else {
                    final handle = '${(c['author'] is Map ? (c['author'] as Map)['h'] : '') ?? c['handle'] ?? ''}';
                    await launchUrl(Uri.parse('https://afghanrasanay.kesug.com/${Uri.encodeComponent(handle)}'), mode: LaunchMode.externalApplication);
                  }
                }, icon: const Icon(Icons.chat_bubble_outline), label: Text(_l('پیغام / اړیکه', 'پیام / تماس', 'Message / Contact'))),
                if ('${c['own']}' == '1') Wrap(spacing: 6, children: [
                  TextButton(onPressed: () async { final title = TextEditingController(text: '${c['title']}'); final details = TextEditingController(text: '${c['body']}'); final ok = await showDialog<bool>(context: context, builder: (dc) => AlertDialog(title: Text(_l('کارت سمول', 'ویرایش کارت', 'Edit card')), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title, decoration: InputDecoration(labelText: _l('سرلیک', 'عنوان', 'Title'))), TextField(controller: details, minLines: 2, maxLines: 5, decoration: InputDecoration(labelText: _l('تفصیل', 'جزئیات', 'Details')))]), actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(_l('لغوه', 'لغو', 'Cancel'))), FilledButton(onPressed: () => Navigator.pop(dc, true), child: Text(_l('خوندي', 'ذخیره', 'Save')))])); if (ok == true) await _act('exEdit', {'id': int.parse('${c['id']}'), 'title': title.text, 'body': details.text}); title.dispose(); details.dispose(); }, child: Text(_l('سمون', 'ویرایش', 'Edit'))),
                  TextButton(onPressed: () => _act('exStatus', {'id': int.parse('${c['id']}'), 'status': 'resolved'}), child: Text(_l('بشپړ شوی', 'تکمیل شد', 'Mark completed'))),
                  TextButton(onPressed: () => _act('exDelete', {'id': int.parse('${c['id']}')}), child: Text(_l('ړنګول', 'حذف', 'Delete'))),
                ]) else TextButton(onPressed: () => _act('exReport', {'id': int.parse('${c['id']}')}), child: Text(_l('راپور', 'گزارش', 'Report'))),
              ])),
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
