import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

class DmPinLockScreen extends StatefulWidget {
  static final Set<String> _unlockedUsers = <String>{};

  static bool isUnlockedFor(String userId) =>
      userId.isNotEmpty && _unlockedUsers.contains(userId);

  static void markUnlocked(String userId) {
    if (userId.isNotEmpty) _unlockedUsers.add(userId);
  }

  static void clearUnlocked([String? userId]) {
    if (userId == null) {
      _unlockedUsers.clear();
    } else {
      _unlockedUsers.remove(userId);
    }
  }

  const DmPinLockScreen({
    super.key,
    required this.api,
    required this.userId,
    required this.onUnlocked,
  });

  final RasanayApi api;
  final String userId;
  final VoidCallback onUnlocked;

  @override
  State<DmPinLockScreen> createState() => _DmPinLockScreenState();
}

class _DmPinLockScreenState extends State<DmPinLockScreen> {
  bool _loading = true;
  bool _confirming = false;
  String _digits = '';
  String? _hash;
  String? _firstEntry;
  String? _error;

  String get _storageKey => 'dm_pin_hash_' + widget.userId;

  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  String _hashPin(String pin, String salt) {
    final value = 'afghan-rasanay-dm-pin-v1:' +
        widget.userId + ':' + salt + ':' + pin;
    final digest = sha256.convert(utf8.encode(value));
    return 'v1:' + salt + ':' + digest.toString();
  }

  Future<void> _loadPin() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final local = preferences.getString(_storageKey);
      String? remote;
      try {
        remote = (await widget.api.dmPinHash())['dm_pin_hash']?.toString();
      } catch (_) {}
      final pattern = RegExp(r'^v1:[a-f0-9]{32}:[a-f0-9]{64}$');
      String? selected;
      if (local != null && pattern.hasMatch(local)) {
        selected = local;
        if (remote == null || !pattern.hasMatch(remote)) {
          try {
            await widget.api.setDmPinHash(local);
          } catch (_) {}
        }
      } else if (remote != null && pattern.hasMatch(remote)) {
        selected = remote;
        await preferences.setString(_storageKey, selected);
      }
      if (!mounted) return;
      setState(() {
        _hash = selected != null && pattern.hasMatch(selected)
            ? selected
            : null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'د پټ کوډ لوستل ناکام شول: $error';
      });
    }
  }

  Future<void> _submit() async {
    if (_digits.length != 4 || _loading) return;
    final entered = _digits;
    setState(() => _error = null);

    if (_hash == null) {
      if (_firstEntry == null) {
        setState(() {
          _firstEntry = entered;
          _confirming = true;
          _digits = '';
        });
        return;
      }
      if (_firstEntry != entered) {
        setState(() {
          _firstEntry = null;
          _confirming = false;
          _digits = '';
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
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_storageKey, hash);
        _hash = hash;
        try {
          await widget.api.setDmPinHash(hash);
        } catch (_) {}
        DmPinLockScreen.markUnlocked(widget.userId);
        if (!mounted) return;
        widget.onUnlocked();
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _digits = '';
          _error = 'پټ کوډ خوندي نه شو: $error';
        });
      }
      return;
    }

    final parts = _hash!.split(':');
    if (parts.length != 3 || parts[0] != 'v1') {
      setState(() => _error = 'خوندي شوی پټ کوډ ناسم دی.');
      return;
    }
    if (_hashPin(entered, parts[1]) != _hash) {
      setState(() {
        _digits = '';
        _error = 'پټ کوډ ناسم دی؛ بیا هڅه وکړئ.';
      });
      return;
    }
    DmPinLockScreen.markUnlocked(widget.userId);
    if (mounted) widget.onUnlocked();
  }

  Future<void> _forgotPin() async {
    final codeCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    bool sending = true;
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
      return;
    }
    sending = false;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('د پټ کوډ بیا رغونه'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (info != null)
                  Text(info, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: '۶ عددي کوډ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: newPinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'نوی ۴ عددي پټ کوډ',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (dialogError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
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
              child: const Text('لغوه'),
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
                        _hash = hash;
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
                  : const Text('تایید'),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    newPinCtrl.dispose();
    if (ok == true && mounted) {
      DmPinLockScreen.markUnlocked(widget.userId);
      widget.onUnlocked();
    }
  }

  void _addDigit(String digit) {
    if (_loading || _digits.length >= 4) return;
    setState(() {
      _digits += digit;
      _error = null;
    });
    if (_digits.length == 4) {
      Future.microtask(_submit);
    }
  }

  void _removeDigit() {
    if (_digits.isEmpty) return;
    setState(() {
      _digits = _digits.substring(0, _digits.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    final setup = _hash == null;
    final title = setup
        ? (_confirming ? 'پټ کوډ بیا ولیکئ' : 'نوی پټ کوډ جوړ کړئ')
        : 'د خبرو اترو پټ کوډ';
    const keys = [
      '1', '2', '3',
      '4', '5', '6',
      '7', '8', '9',
      '', '0', 'back',
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('خوندي خبرې اترې'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    setup
                        ? 'د دې حساب د پیغامونو لپاره څلور عددي پټ کوډ وټاکئ.'
                        : 'د پیغامونو د لیدلو لپاره خپل څلور عددي پټ کوډ دننه کړئ.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      4,
                      (index) => Container(
                        width: 13,
                        height: 13,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index < _digits.length
                              ? Colors.white
                              : Colors.transparent,
                          border: Border.all(
                            color: Colors.white70,
                            width: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFF6B7A),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: keys.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 16,
                      childAspectRatio: 1.55,
                    ),
                    itemBuilder: (context, index) {
                      final key = keys[index];
                      if (key.isEmpty) return const SizedBox.shrink();
                      final back = key == 'back';
                      return InkWell(
                        borderRadius: BorderRadius.circular(40),
                        onTap: back ? _removeDigit : () => _addDigit(key),
                        child: Center(
                          child: back
                              ? const Icon(
                                  Icons.backspace_outlined,
                                  color: Colors.white,
                                  size: 22,
                                )
                              : Text(
                                  key,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _digits.length == 4 ? _submit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0088FF),
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: const Text('دوام'),
                    ),
                  ),
                  if (!setup) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _forgotPin,
                      child: const Text(
                        'پټ کوډ مو هېر شوی؟',
                        style: TextStyle(color: Color(0xFF0088FF)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DmVoiceRecordButton extends StatefulWidget {
  const DmVoiceRecordButton({
    super.key,
    required this.onSend,
    this.enabled = true,
  });

  final Future<void> Function(String path, int durationSeconds) onSend;
  final bool enabled;

  @override
  State<DmVoiceRecordButton> createState() => _DmVoiceRecordButtonState();
}

class _DmVoiceRecordButtonState extends State<DmVoiceRecordButton> {
  final AudioRecorder _recorder = AudioRecorder();
  DateTime? _startedAt;
  bool _recording = false;
  bool _uploading = false;

  Future<void> _toggle() async {
    if (!widget.enabled || _uploading) return;
    if (!_recording) {
      try {
        if (!await _recorder.hasPermission()) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('د مایکروفون اجازه اړینه ده.')),
            );
          }
          return;
        }
        final directory = await getTemporaryDirectory();
        final stamp = DateTime.now().microsecondsSinceEpoch.toString();
        final path = directory.path + '/dm_voice_' + stamp + '.m4a';
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 64000,
            sampleRate: 44100,
          ),
          path: path,
        );
        if (mounted) {
          setState(() {
            _recording = true;
            _startedAt = DateTime.now();
          });
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('غږ ثبت نه شو: $error')),
          );
        }
      }
      return;
    }

    String? path;
    final duration = _startedAt == null
        ? 0
        : DateTime.now().difference(_startedAt!).inSeconds;
    try {
      path = await _recorder.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _recording = false;
        _startedAt = null;
        _uploading = true;
      });
    }
    if (path == null || duration < 1 || duration > 120) {
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _uploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('غږ باید له ۱ تر ۱۲۰ ثانیو وي.')),
        );
      }
      return;
    }
    try {
      await widget.onSend(path, duration);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('غږیز پیغام ونه لېږل شو: $error')),
        );
      }
    } finally {
      try {
        await File(path).delete();
      } catch (_) {}
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  void dispose() {
    if (_recording) _recorder.stop();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _recording
          ? 'غږ ثبتول بندول او لېږل'
          : 'غږیز پیغام ثبتول',
      onPressed: widget.enabled ? _toggle : null,
      icon: _uploading
          ? const SizedBox(
              width: 19,
              height: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              _recording
                  ? Icons.stop_circle_outlined
                  : Icons.mic_none_rounded,
              size: 19,
              color: _recording ? Colors.red : null,
            ),
    );
  }
}

class DmVoiceMessagePlayer extends StatefulWidget {
  const DmVoiceMessagePlayer({
    super.key,
    this.api,
    required this.url,
    required this.durationSeconds,
  });

  final RasanayApi? api;
  final String url;
  final int durationSeconds;

  @override
  State<DmVoiceMessagePlayer> createState() => _DmVoiceMessagePlayerState();
}

class _DmVoiceMessagePlayerState extends State<DmVoiceMessagePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.stop();
        if (mounted) setState(() => _playing = false);
        return;
      }
      if (widget.api != null) {
        final file = await widget.api!.downloadAudioToCache(widget.url);
        await _player.play(DeviceFileSource(file.path));
      } else {
        await _player.play(UrlSource(widget.url));
      }
      if (mounted) setState(() => _playing = true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('غږ ونه غږېد: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: _playing ? 'غږ بندول' : 'غږیز پیغام غږول',
          onPressed: _toggle,
          icon: Icon(
            _playing
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outline_rounded,
            size: 23,
          ),
        ),
        Text(
          'غږیز پیغام · ' + widget.durationSeconds.toString() + ' ثانیې',
          style: const TextStyle(height: 1.45, fontSize: 12),
        ),
      ],
    );
  }
}
