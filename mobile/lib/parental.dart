import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'app_utils.dart' show Text, localizeDigits, tr;
import 'api_client.dart';

Timer startParentalPing(RasanayApi api) => Timer.periodic(
      const Duration(seconds: 60),
      (_) async {
        final state = WidgetsBinding.instance.lifecycleState;
        if (state != null && state != AppLifecycleState.resumed) return;
        try {
          await api.send('parentalPing', {});
        } catch (_) {}
      },
    );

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
  final TextEditingController code = TextEditingController();
  Map<String, dynamic>? data;
  String message = '';
  bool _busy = false;
  bool _showAddTeen = false;
  String? _inviteCode;
  DateTime? _inviteExpiresAt;
  Duration _inviteRemaining = Duration.zero;
  Timer? _inviteTimer;

  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    _inviteTimer?.cancel();
    code.dispose();
    super.dispose();
  }

  void _updateInviteCountdown() {
    if (!mounted) return;
    final expiry = _inviteExpiresAt;
    if (expiry == null) return;
    final left = expiry.difference(DateTime.now());
    final remaining = left.isNegative ? Duration.zero : left;
    setState(() => _inviteRemaining = remaining);
    if (remaining == Duration.zero) _inviteTimer?.cancel();
  }

  void _startInviteCountdown() {
    _inviteTimer?.cancel();
    _inviteTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateInviteCountdown(),
    );
    _updateInviteCountdown();
  }

  String get _countdownLabel {
    final total = _inviteRemaining.inSeconds;
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return localizeDigits('$minutes:$seconds');
  }

  Future<void> run([String? route, Map<String, dynamic>? body]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (route != null) {
        final response = await widget.api.send(route, body ?? {});
        if (route == 'parentalInvite') {
          final generated = response is Map
              ? '${response['code'] ?? ''}'.trim().toUpperCase()
              : '';
          if (!RegExp(r'^[A-F0-9]{10}$').hasMatch(generated)) {
            throw const FormatException('د بلنې کوډ جوړ نه شو؛ بیا هڅه وکړئ.');
          }
          _inviteCode = generated;
          _inviteExpiresAt = DateTime.now().add(const Duration(minutes: 15));
          _showAddTeen = true;
          _startInviteCountdown();
        } else if (route == 'parentalAccept') {
          code.clear();
          _inviteCode = null;
          _inviteExpiresAt = null;
          _inviteTimer?.cancel();
          _showAddTeen = false;
        }
      }

      final status = await widget.api.get('parentalStatus');
      if (status is! Map) {
        throw const FormatException('د والدینو د کنټرول معلومات ترلاسه نه شول.');
      }
      if (!mounted) return;
      setState(() {
        data = Map<String, dynamic>.from(status);
        message = '';
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        message = '$error';
        _busy = false;
      });
    }
  }

  Future<void> _copyInviteCode() async {
    final invite = _inviteCode;
    if (invite == null || _inviteRemaining.inSeconds <= 0) return;
    await Clipboard.setData(ClipboardData(text: invite));
    if (!mounted) return;
    setState(() => message = tr('د بلنې کوډ کاپي شو.'));
  }

  Future<void> _shareInviteCode() async {
    final invite = _inviteCode;
    if (invite == null || _inviteRemaining.inSeconds <= 0) return;
    await Share.share(
      '${tr('د والدینو د نښلولو کوډ')}: $invite\n'
      '${tr('دا کوډ یوازې ۱۵ دقیقې اعتبار لري.')}',
      subject: tr('د نوا د والدینو بلنه'),
    );
  }

  void _openAddTeen() => setState(() {
        _showAddTeen = true;
        message = '';
      });

  void _closeAddTeen() => setState(() {
        _showAddTeen = false;
        message = '';
      });

  Widget _scopeCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<String> items,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                    softWrap: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 7, color: color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item,
                        softWrap: true,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _messageCard() {
    if (message.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, softWrap: true),
      ),
    );
  }

  Widget _introScreen() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 8),
        Icon(
          Icons.family_restroom_rounded,
          size: 54,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          'د والدینو کنټرول',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'دا وسیله د تنکي ځوان د سکرین وخت او د اړیکو ځینې حدود اداره کوي، خو شخصي محرمیت یې ساتي.',
          textAlign: TextAlign.center,
          softWrap: true,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        _scopeCard(
          title: 'څه کولی شئ؟',
          icon: Icons.check_circle_outline_rounded,
          color: Theme.of(context).colorScheme.primary,
          items: const [
            'د ورځې د اپ کارولو لپاره د وخت حد ټاکل.',
            'حساس پوسټونه پټول.',
            'پیغامونه او زنګونه یوازې له والدینو سره محدودول.',
            'د ورځې د کارونې دقیقې کتل.',
          ],
        ),
        _scopeCard(
          title: 'څه نه شئ کولی؟',
          icon: Icons.shield_outlined,
          color: Theme.of(context).colorScheme.secondary,
          items: const [
            'د تنکي ځوان شخصي پیغامونه او د چټ متن لوستل.',
            'د هغه د موقعیت یا شخصي فعالیتونو څارل.',
            'د هغه په نوم پوسټ یا پیغام لېږل.',
            'له اجازې پرته د هغه حساب ته ننوتل.',
          ],
        ),
        const SizedBox(height: 10),
        _messageCard(),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _busy ? null : _openAddTeen,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('پیل کړئ'),
        ),
      ],
    );
  }

  Widget _addTeenScreen() {
    final invite = _inviteCode;
    final activeInvite = invite != null && _inviteRemaining.inSeconds > 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _closeAddTeen,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('بېرته'),
          ),
        ),
        Text(
          'تنکی ځوان اضافه کړئ',
          style: Theme.of(context).textTheme.headlineSmall,
          softWrap: true,
        ),
        const SizedBox(height: 8),
        const Text(
          'د بلنې کوډ د جوړېدو له شېبې ۱۵ دقیقې اعتبار لري. کوډ له تنکي ځوان سره شریک کړئ؛ هغه یې په خپل حساب کې دننه کوي.',
          softWrap: true,
        ),
        const SizedBox(height: 16),
        if (activeInvite) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: QrImageView(
                      data: invite,
                      version: QrVersions.auto,
                      size: 224,
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'د بلنې QR کوډ',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    invite,
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.timer_outlined, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        '${tr('اعتبار پاتې دی')}: $_countdownLabel',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _copyInviteCode,
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('کوډ کاپي کړئ'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _shareInviteCode,
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('شریکول'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    invite == null
                        ? Icons.qr_code_2_rounded
                        : Icons.timer_off_outlined,
                    size: 42,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    invite == null
                        ? 'د بلنې کوډ لا نه دی جوړ شوی.'
                        : 'د پخواني بلنې کوډ موده پای ته رسېدلې ده.',
                    textAlign: TextAlign.center,
                    softWrap: true,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => run('parentalInvite'),
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('د بلنې کوډ جوړ کړئ'),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_busy) const LinearProgressIndicator(),
        _messageCard(),
      ],
    );
  }

  Widget child(Map<String, dynamic> k) => Card(
        child: Column(
          children: [
            ListTile(
              title: Text('${k['name']}'),
              subtitle: Text(
                '${tr('نن')} ${localizeDigits('${k['used_minutes']}')} ${tr('دقیقې')}',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextFormField(
                initialValue: '${k['daily_minutes']}',
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr('ورځنۍ دقیقې (۰ = بې حده)'),
                ),
                onChanged: (value) {
                  k['daily_minutes'] =
                      int.tryParse(value) ?? k['daily_minutes'];
                },
              ),
            ),
            for (final option in _options.entries)
              SwitchListTile(
                title: Text(option.value),
                value: '${k[option.key]}' == '1',
                onChanged: _busy
                    ? null
                    : (value) => setState(
                          () => k[option.key] = value ? 1 : 0,
                        ),
              ),
            OverflowBar(
              children: [
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => run('parentalUpdate', {
                            'id': k['id'],
                            'daily_minutes':
                                int.tryParse('${k['daily_minutes']}') ?? 0,
                            for (final key in _options.keys)
                              key: '${k[key]}' == '1',
                          }),
                  child: const Text('خوندي کول'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => run('parentalUnlink', {'id': k['id']}),
                  child: const Text('نښلول پرې کړه'),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _parentDashboard(List<Map<String, dynamic>> children) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'د نښلول شوو تنکیو ځوانانو د وخت او محدودیتونو اداره وکړئ.',
          softWrap: true,
        ),
        const SizedBox(height: 12),
        for (final teen in children) child(teen),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _busy ? null : _openAddTeen,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('بل تنکی ځوان اضافه کړئ'),
        ),
        if (_busy) const LinearProgressIndicator(),
        _messageCard(),
      ],
    );
  }

  Widget _teenLinkScreen(int? age) {
    if (age == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text(
            'د بلنې منلو لپاره لومړی د خپل حساب د زېږون نېټه بشپړه کړئ.',
            softWrap: true,
          ),
        ],
      );
    }
    if (age >= 18) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text(
            'د والدینو بلنه یوازې د ۱۸ کلونو څخه د کم عمر حساب منلی شي.',
            softWrap: true,
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'د مور یا پلار د بلنې کوډ دلته ولیکئ. د منلو وروسته به ټاکل شوي د وخت او اړیکو حدود فعال شي.',
          softWrap: true,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: code,
          textCapitalization: TextCapitalization.characters,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: tr('د بلنې کوډ'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy || code.text.trim().isEmpty
              ? null
              : () => run('parentalAccept', {'code': code.text.trim()}),
          child: const Text('منم او نښلوم'),
        ),
        if (_busy) const LinearProgressIndicator(),
        _messageCard(),
      ],
    );
  }

  Widget _teenLinkedScreen() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Icon(Icons.family_restroom_rounded, size: 44),
                const SizedBox(height: 12),
                const Text(
                  'ستاسې حساب د والدینو تر کنټرول لاندې دی.',
                  textAlign: TextAlign.center,
                  softWrap: true,
                ),
                const SizedBox(height: 6),
                const Text(
                  'ستاسې شخصي پیغامونه د والدینو لپاره نه ښکاره کېږي؛ یوازې ټاکل شوي وخت او د اړیکو حدود پلي کېږي.',
                  textAlign: TextAlign.center,
                  softWrap: true,
                ),
              ],
            ),
          ),
        ),
        _messageCard(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = data;
    final age = int.tryParse('${current?['age']}');
    final rawChildren = current?['children'];
    final children = rawChildren is List
        ? rawChildren
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : <Map<String, dynamic>>[];

    Widget body;
    if (current == null) {
      body = Center(
        child: _busy
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _messageCard(),
                  FilledButton(
                    onPressed: () => run(),
                    child: const Text('بیا هڅه وکړئ'),
                  ),
                ],
              ),
      );
    } else if (current['mine'] != null) {
      body = _teenLinkedScreen();
    } else if (age != null && age >= 18) {
      if (_showAddTeen) {
        body = _addTeenScreen();
      } else if (children.isEmpty) {
        body = _introScreen();
      } else {
        body = _parentDashboard(children);
      }
    } else {
      body = _teenLinkScreen(age);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('د والدینو کنټرول')),
      body: body,
    );
  }
}
