import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'app_utils.dart' show Text, tr;
import 'api_client.dart';

Timer startParentalPing(RasanayApi api) => Timer.periodic(const Duration(seconds: 60), (_) async {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      try {
        await api.send('parentalPing', {});
      } catch (_) {}
    });

const _options = {
  'filter_sensitive': 'حساس پوسټونه پټ کړه',
  'restrict_dm': 'پیغام یوازې له والدینو سره',
  'restrict_calls': 'زنګ یوازې له والدینو سره',
};

class ParentalPage extends StatefulWidget {
  const ParentalPage({super.key, required this.api});
  final RasanayApi api;
  @override
  State<ParentalPage> createState() => _ParentalPageState();
}

class _ParentalPageState extends State<ParentalPage> {
  final code = TextEditingController();
  Map<String, dynamic>? data;
  String message = '';

  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> run([String? route, Map<String, dynamic>? body]) async {
    try {
      var note = '';
      if (route != null) {
        final r = await widget.api.send(route, body ?? {});
        if (route == 'parentalInvite') note = 'کوډ (۱۵ دقیقې): ${r['code']}';
      }
      final s = await widget.api.get('parentalStatus');
      data = Map<String, dynamic>.from(s as Map);
      message = note;
    } catch (e) {
      message = '$e';
    }
    if (mounted) setState(() {});
  }

  Widget child(Map<String, dynamic> k) => Card(
        child: Column(children: [
          ListTile(title: Text('${k['name']}'), subtitle: Text('${tr('نن')} ${k['used_minutes']} ${tr('دقیقې')}')),
          TextFormField(
            initialValue: '${k['daily_minutes']}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'ورځنۍ دقیقې (۰ = بې حده)'),
            onChanged: (v) => k['daily_minutes'] = int.tryParse(v) ?? k['daily_minutes'],
          ),
          for (final o in _options.entries)
            SwitchListTile(
              title: Text(o.value),
              value: '${k[o.key]}' == '1',
              onChanged: (v) => setState(() => k[o.key] = v ? 1 : 0),
            ),
          OverflowBar(children: [
            TextButton(
              onPressed: () => run('parentalUpdate', {
                'id': k['id'],
                'daily_minutes': int.tryParse('${k['daily_minutes']}') ?? 0,
                for (final key in _options.keys) key: '${k[key]}' == '1',
              }),
              child: const Text('خوندي کول'),
            ),
            TextButton(onPressed: () => run('parentalUnlink', {'id': k['id']}), child: const Text('نښلول پرې کړه')),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = data;
    final age = int.tryParse('${d?['age']}');
    return Scaffold(
      appBar: AppBar(title: const Text('د والدینو کنټرول')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (message.isNotEmpty) SelectableText(message),
        if (d != null) ...[
          for (final k in d['children'] as List) child(k as Map<String, dynamic>),
          if (d['mine'] != null)
            const Text('ستاسې حساب د والدینو تر کنټرول لاندې دی.')
          else if (age != null && age >= 18)
            FilledButton(onPressed: () => run('parentalInvite'), child: const Text('د ماشوم لپاره کوډ جوړ کړه'))
          else ...[
            const Text('د کوډ په ورکولو سره مور/پلار ستاسې وخت، پوسټونه، پیغام او زنګ محدودولی شي. یوازې هغوی یې پرې کولی شي.'),
            TextField(controller: code, decoration: const InputDecoration(labelText: 'کوډ')),
            FilledButton(onPressed: () => run('parentalAccept', {'code': code.text.trim()}), child: const Text('منم او نښلوم')),
          ],
        ],
      ]),
    );
  }
}
