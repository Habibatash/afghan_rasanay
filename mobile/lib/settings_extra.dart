import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'app_utils.dart' as app;
import 'app_utils.dart' show Text, tr;

/// Accessibility preferences (text size, reduced motion) stored on-device.
class AccessibilityPrefs {
  AccessibilityPrefs._();

  static final ValueNotifier<double> textScale = ValueNotifier<double>(1.0);
  static final ValueNotifier<bool> reduceMotion = ValueNotifier<bool>(false);
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final scale = prefs.getDouble('a11y_text_scale') ?? 1.0;
      textScale.value = scale.clamp(0.85, 1.6).toDouble();
      reduceMotion.value = prefs.getBool('a11y_reduce_motion') ?? false;
    } catch (_) {}
  }

  static Future<void> setTextScale(double value) async {
    textScale.value = value.clamp(0.85, 1.6).toDouble();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('a11y_text_scale', textScale.value);
    } catch (_) {}
  }

  static Future<void> setReduceMotion(bool value) async {
    reduceMotion.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('a11y_reduce_motion', value);
    } catch (_) {}
  }
}

class AccessibilitySettingsPage extends StatelessWidget {
  const AccessibilitySettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    AccessibilityPrefs.ensureLoaded();
    return Scaffold(
      appBar: AppBar(title: const app.Text('لاسرسی وړتیا')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const app.Text(
            'د لیکنې اندازه',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<double>(
            valueListenable: AccessibilityPrefs.textScale,
            builder: (context, scale, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: app.Text(
                      'دا د لیکنې اندازې یوه بېلګه ده. د سلایډر په ښکلولو سره په ټول اپ کې متن لوی یا واړه کېږي.',
                      style: TextStyle(
                        fontSize: 15 * (scale == 1.0 ? 1.0 : scale),
                        height: 1.6,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Text('Aa', style: TextStyle(fontSize: 13)),
                    Expanded(
                      child: Slider(
                        min: 0.85,
                        max: 1.6,
                        divisions: 5,
                        value: scale.clamp(0.85, 1.6).toDouble(),
                        onChanged: (value) =>
                            AccessibilityPrefs.setTextScale(value),
                      ),
                    ),
                    const Text('Aa', style: TextStyle(fontSize: 22)),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => AccessibilityPrefs.setTextScale(1.0),
                    child: const app.Text('اصلي اندازه'),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 26),
          ValueListenableBuilder<bool>(
            valueListenable: AccessibilityPrefs.reduceMotion,
            builder: (context, value, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const app.Text('د حرکت کمول'),
              subtitle: const app.Text(
                'په اپ کې د انیمېشنونو او لېږدېدونکو اغېزو اندازه کمېږي.',
              ),
              value: value,
              onChanged: (next) => AccessibilityPrefs.setReduceMotion(next),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return bytes.toString() + ' B';
  if (bytes < 1024 * 1024) return (bytes / 1024).toStringAsFixed(1) + ' KB';
  if (bytes < 1024 * 1024 * 1024) {
    return (bytes / (1024 * 1024)).toStringAsFixed(1) + ' MB';
  }
  return (bytes / (1024 * 1024 * 1024)).toStringAsFixed(2) + ' GB';
}

Future<int> _directorySize(Directory directory) async {
  var total = 0;
  final pending = <Future<int>>[];
  Future<int> safeLength(File file) async {
    try {
      return await file.length();
    } catch (_) {
      return 0;
    }
  }

  Future<void> flushBatch() async {
    if (pending.isEmpty) return;
    final sizes = await Future.wait(pending);
    total += sizes.fold<int>(0, (sum, size) => sum + size);
    pending.clear();
  }

  try {
    if (!await directory.exists()) return 0;
    await for (final entity
        in directory.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        pending.add(safeLength(entity));
        if (pending.length >= 32) await flushBatch();
      }
    }
    await flushBatch();
  } catch (_) {
    await flushBatch();
  }
  return total;
}

Future<void> _clearDirectory(Directory directory) async {
  try {
    if (!await directory.exists()) return;
    await for (final entity in directory.list(followLinks: false)) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {}
    }
  } catch (_) {}
}

/// "Manage storage" screen: shows temporary/cache size and clears it.
class StorageManagementPage extends StatefulWidget {
  const StorageManagementPage({super.key});

  @override
  State<StorageManagementPage> createState() => _StorageManagementPageState();
}

class _StorageManagementPageState extends State<StorageManagementPage> {
  bool _loading = false;
  bool _clearing = false;
  int _cacheBytes = 0;
  int _documentsBytes = 0;
  int _supportBytes = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    var sizes = const <int>[0, 0, 0];
    try {
      final directories = await Future.wait<Directory>([
        getTemporaryDirectory(),
        getApplicationDocumentsDirectory(),
        getApplicationSupportDirectory(),
      ]);
      sizes = await Future.wait<int>(directories.map(_directorySize));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _cacheBytes = sizes[0];
      _documentsBytes = sizes[1];
      _supportBytes = sizes[2];
      _loading = false;
    });
  }

  Future<void> _clear() async {
    setState(() => _clearing = true);
    try {
      await _clearDirectory(await getTemporaryDirectory());
    } catch (_) {}
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await _refresh();
    if (!mounted) return;
    setState(() => _clearing = false);
    app.showAppSnackBar(context, 'ذخیره پاکه شوه.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const app.Text('د ذخیرې مدیریت')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.perm_media_outlined),
                  title: const app.Text('د رسنۍ او شبکې لنډمهاله ذخیره'),
                  trailing: Text(
                    _formatBytes(_cacheBytes),
                    textDirection: TextDirection.ltr,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_outlined),
                  title: const app.Text('د اسنادو ذخیره'),
                  subtitle: const app.Text('پېش‌لیکونه او هغه فایلونه چې اپ ورته اړتیا لري.'),
                  trailing: Text(_formatBytes(_documentsBytes), textDirection: TextDirection.ltr),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_applications_outlined),
                  title: const app.Text('د اپ ملاتړ فایلونه'),
                  trailing: Text(_formatBytes(_supportBytes), textDirection: TextDirection.ltr),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.image_outlined),
                  title: const app.Text('په حافظه کې انځورونه'),
                  trailing: Text(
                    PaintingBinding.instance.imageCache.currentSize.toString(),
                    textDirection: TextDirection.ltr,
                  ),
                ),
                const Divider(height: 24),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !_clearing,
                  leading: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: app.Text(
                    'ټوله ذخیره پاکول',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  subtitle: const app.Text(
                    'ستاسو حساب، پوسټونه او امستنې نه ړنګېږي.',
                  ),
                  trailing: _clearing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _clearing ? null : _clear,
                ),
              ],
            ),
    );
  }
}

/// Read-only "Account data" screen (email, verification, privacy, dates).
class AccountDataPage extends StatelessWidget {
  const AccountDataPage({super.key, required this.rows});

  /// Each entry: key = label (Pashto source text), value = display value.
  final List<MapEntry<String, String>> rows;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const app.Text('د حساب ډاټا')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final row = rows[index];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: app.Text(
              row.key,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              row.value.isEmpty ? '—' : row.value,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.start,
            ),
          );
        },
      ),
    );
  }
}

/// Change the 4-digit DM passcode (same hash format as the lock screen).
class ChangeDmPinPage extends StatefulWidget {
  const ChangeDmPinPage({super.key, required this.api, required this.userId});

  final RasanayApi api;
  final String userId;

  @override
  State<ChangeDmPinPage> createState() => _ChangeDmPinPageState();
}

class _ChangeDmPinPageState extends State<ChangeDmPinPage> {
  static final RegExp _pattern = RegExp(r'^v1:[a-f0-9]{32}:[a-f0-9]{64}$');

  bool _loading = true;
  int _step = 0; // 0 current, 1 new, 2 confirm
  String _digits = '';
  String _first = '';
  String? _hash;
  String? _error;

  String get _storageKey => 'dm_pin_hash_' + widget.userId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _hashPin(String pin, String salt) {
    final value = 'afghan-rasanay-dm-pin-v1:' +
        widget.userId +
        ':' +
        salt +
        ':' +
        pin;
    return 'v1:' + salt + ':' + sha256.convert(utf8.encode(value)).toString();
  }

  Future<void> _load() async {
    String? selected;
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = prefs.getString(_storageKey);
      String? remote;
      try {
        remote = (await widget.api.dmPinHash())['dm_pin_hash']?.toString();
      } catch (_) {}
      selected = remote != null && _pattern.hasMatch(remote) ? remote : local;
      if (selected != null && !_pattern.hasMatch(selected)) selected = null;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _hash = selected;
      _step = selected == null ? 1 : 0;
      _loading = false;
    });
  }

  String get _title {
    if (_step == 0) return 'اوسنی پټ کوډ ولیکئ';
    if (_step == 1) return 'نوی پټ کوډ جوړ کړئ';
    return 'پټ کوډ تایید کړئ';
  }

  String get _hint {
    if (_step == 0) return 'د دوام لپاره خپل اوسنی څلور رقمي پټ کوډ ولیکئ.';
    if (_step == 1) return 'دا کوډ ستاسو د پیغامونو د خوندیتوب لپاره کارول کېږي.';
    return 'د تایید لپاره همدا کوډ بیا ولیکئ.';
  }

  Future<void> _forgotPin() async {
    final codeCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    bool sending = false;
    String? info;
    String? dialogError;
    try {
      final res = await widget.api.sendDmPinResetCode();
      final hint = res['email_hint']?.toString() ?? '';
      info = hint.isNotEmpty
          ? 'ستاسې برېښنالیک ($hint) ته ۶ عددي کوډ ولېږل شو.'
          : 'ستاسې برېښنالیک ته ۶ عددي کوډ ولېږل شو.';
    } catch (e) {
      if (!mounted) return;
      app.showAppSnackBar(context, '$e');
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const app.Text('د پټ کوډ بیا رغونه'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (info != null)
                  app.Text(info, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textDirection: app.AppLanguage.direction,
                  decoration: const InputDecoration(
                    labelText: tr('۶ عددي کوډ'),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: newPinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  textDirection: app.AppLanguage.direction,
                  decoration: const InputDecoration(
                    labelText: tr('نوی ۴ عددي پټ کوډ'),
                    border: OutlineInputBorder(),
                  ),
                ),
                if (dialogError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: app.Text(
                      dialogError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx, false),
              child: const app.Text('لغوه'),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      final c = codeCtrl.text.trim();
                      final p = newPinCtrl.text.trim();
                      if (!RegExp(r'^\d{6}$').hasMatch(c)) {
                        setDialog(() => dialogError = '۶ عددي کوډ سم ولیکئ.');
                        return;
                      }
                      if (!RegExp(r'^\d{4}$').hasMatch(p)) {
                        setDialog(() => dialogError = 'نوی پټ کوډ باید ۴ شمېرې وي.');
                        return;
                      }
                      setDialog(() {
                        sending = true;
                        dialogError = null;
                      });
                      try {
                        final random = math.Random.secure();
                        final salt = List.generate(
                          16,
                          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
                        ).join();
                        final hash = _hashPin(p, salt);
                        await widget.api.resetDmPinWithCode(c, hash);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString(_storageKey, hash);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDialog(() {
                          sending = false;
                          dialogError = '$e';
                        });
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const app.Text('تایید'),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    newPinCtrl.dispose();
    if (ok == true && mounted) {
      app.showAppSnackBar(context, 'پټ کوډ مو په بریالیتوب بدل شو.');
      Navigator.pop(context, true);
    }
  }

  void _press(String digit) {
    if (_digits.length >= 4) return;
    setState(() {
      _digits += digit;
      _error = null;
    });
    if (_digits.length == 4) {
      Future<void>.delayed(const Duration(milliseconds: 120), _submit);
    }
  }

  void _backspace() {
    if (_digits.isEmpty) return;
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  Future<void> _submit() async {
    if (!mounted || _digits.length != 4) return;
    final entered = _digits;
    if (_step == 0) {
      final parts = (_hash ?? '').split(':');
      if (parts.length != 3 || _hashPin(entered, parts[1]) != _hash) {
        setState(() {
          _digits = '';
          _error = 'پټ کوډ ناسم دی؛ بیا هڅه وکړئ.';
        });
        return;
      }
      setState(() {
        _digits = '';
        _step = 1;
      });
      return;
    }
    if (_step == 1) {
      setState(() {
        _first = entered;
        _digits = '';
        _step = 2;
      });
      return;
    }
    if (_first != entered) {
      setState(() {
        _first = '';
        _digits = '';
        _step = 1;
        _error = 'پټ کوډونه سره برابر نه دي؛ له سره یې ولیکئ.';
      });
      return;
    }
    final random = math.Random.secure();
    final salt = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final hash = _hashPin(entered, salt);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, hash);
      try {
        await widget.api.setDmPinHash(hash);
      } catch (_) {}
      if (!mounted) return;
      app.showAppSnackBar(context, 'پټ کوډ مو په بریالیتوب بدل شو.');
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _digits = '';
        _error = 'پټ کوډ خوندي نه شو: $error';
      });
    }
  }

  Widget _key(String label) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => _press(label),
            child: Text(label, style: const TextStyle(fontSize: 24)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const app.Text('د پټ کوډ بدلول')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 40).clamp(0.0, double.infinity),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          children: [
                  app.Text(
                    _title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  app.Text(_hint, textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        4,
                        (i) => Container(
                          width: 26,
                          height: 26,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.outline, width: 2),
                            color: i < _digits.length
                                ? scheme.primary
                                : Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: Center(
                      child: _error == null
                          ? null
                          : app.Text(
                              _error!,
                              style: TextStyle(color: scheme.error),
                              textAlign: TextAlign.center,
                            ),
                    ),
                  ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Column(
                          children: [
                            Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      children: [
                        Row(children: [_key('1'), _key('2'), _key('3')]),
                        Row(children: [_key('4'), _key('5'), _key('6')]),
                        Row(children: [_key('7'), _key('8'), _key('9')]),
                        Row(
                          children: [
                            const Expanded(child: SizedBox()),
                            _key('0'),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: IconButton(
                                  onPressed: _backspace,
                                  icon: const Icon(Icons.backspace_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                            ),
                            ),
                            if (_step == 0) ...[
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: _forgotPin,
                                child: const app.Text('پټ کوډ مو هېر شوی؟'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
