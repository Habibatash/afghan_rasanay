import 'package:flutter/material.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'app_utils.dart' as app;
import 'app_utils.dart' show Text;
import 'x_pages.dart';

/// Local, account-specific muted-word preferences.
class MutedWordsStore {
  MutedWordsStore._();

  static const String _keyPrefix = 'afghan_rasanay_muted_words_v1_';
  static final ValueNotifier<Set<String>> words =
      ValueNotifier<Set<String>>(<String>{});
  static String? _activeAccountKey;
  static bool _loaded = false;

  static String _storageKey(RasanayApi api) {
    final safeKey = api.accountKey.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9_-]'),
      '_',
    );
    return '$_keyPrefix$safeKey';
  }

  static String _normalize(String value) => value.trim().toLowerCase();

  static Future<void> loadFor(RasanayApi api) async {
    final key = _storageKey(api);
    if (_activeAccountKey == key && _loaded) return;
    _activeAccountKey = key;
    _loaded = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(key) ?? const <String>[];
      if (_activeAccountKey == key) {
        words.value = Set<String>.unmodifiable(
          saved.map(_normalize).where((value) => value.isNotEmpty),
        );
      }
      try {
        final remote = await api.mutedWords();
        final remoteWords = (remote['words'] is List ? remote['words'] as List : const <dynamic>[])
            .whereType<String>().map(_normalize).where((value) => value.isNotEmpty).toSet();
        if (_activeAccountKey == key) {
          words.value = Set<String>.unmodifiable(remoteWords);
          await prefs.setStringList(key, remoteWords.toList());
        }
      } catch (_) {
        // Keep the locally cached list available while offline.
      }
    } catch (_) {
      if (_activeAccountKey == key) {
        words.value = <String>{};
      }
    } finally {
      if (_activeAccountKey == key) _loaded = true;
    }
  }

  static Future<void> saveFor(RasanayApi api, Iterable<String> values) async {
    final key = _storageKey(api);
    final normalized = <String>{};
    for (final value in values) {
      final word = _normalize(value);
      if (word.isNotEmpty) normalized.add(word);
    }
    await api.saveMutedWords(normalized.toList());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, normalized.toList());
    if (_activeAccountKey == key) {
      words.value = Set<String>.unmodifiable(normalized);
      _loaded = true;
    }
  }

  static bool mutesPost(Map<String, dynamic> post) {
    if (!_loaded || words.value.isEmpty) return false;
    final content = [
      post['text'],
      post['content'],
      post['caption'],
      post['title'],
      post['body'],
    ].where((value) => value != null).join(' ').toLowerCase();
    return words.value.any(content.contains);
  }
}

class MutedWordsPage extends StatefulWidget {
  const MutedWordsPage({super.key, required this.api});

  final RasanayApi api;

  @override
  State<MutedWordsPage> createState() => _MutedWordsPageState();
}

class _MutedWordsPageState extends State<MutedWordsPage> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await MutedWordsStore.loadFor(widget.api);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addWord() async {
    final word = _controller.text.trim();
    if (word.isEmpty || _saving || _loading) return;
    if (word.length > 80) {
      _showMessage(app.tr('کلمه باید تر ۸۰ تورو لنډه وي.'));
      return;
    }
    final current = MutedWordsStore.words.value;
    if (current.any((value) => value.toLowerCase() == word.toLowerCase())) {
      _controller.clear();
      return;
    }
    await _saveWords([...current, word]);
    if (mounted) _controller.clear();
  }

  Future<void> _removeWord(String word) async {
    final next = MutedWordsStore.words.value
        .where((value) => value != word)
        .toList();
    await _saveWords(next);
  }

  Future<void> _saveWords(Iterable<String> values) async {
    setState(() => _saving = true);
    try {
      await MutedWordsStore.saveFor(widget.api, values);
    } catch (error) {
      if (mounted) _showMessage(app.tr('بدلون خوندي نه شو: ') + '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    app.showAppSnackBar(context, message);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(app.tr('خاموشې شوې کلمې'))),
      floatingActionButton: XSettingsFloatingAddPill(
        tooltip: app.tr('کلمه اضافه کړئ'),
        onPressed: _loading || _saving ? null : _addWord,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              app.tr(
                'هغه کلمې یا عبارتونه ولیکئ چې نه غواړئ د کور په Feed کې یې پوسټونه ووینئ.',
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLength: 80,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addWord(),
                    decoration: InputDecoration(
                      labelText: app.tr('نوې کلمه یا عبارت'),
                      border: const OutlineInputBorder(),
                      counterText: '',
                    ),
                  ),
                ),

              ],
            ),
            const SizedBox(height: 8),
            if (_saving) const LinearProgressIndicator(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ValueListenableBuilder<Set<String>>(
                      valueListenable: MutedWordsStore.words,
                      builder: (context, values, _) {
                        if (values.isEmpty) {
                          return Center(
                            child: Text(
                              app.tr('تر اوسه مو کومه کلمه نه ده خاموشه کړې.'),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        final sorted = values.toList()..sort();
                        return ListView.separated(
                          padding: const EdgeInsets.only(bottom: 84),
                          itemCount: sorted.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final word = sorted[index];
                            return ListTile(
                              title: Text(word),
                              trailing: IconButton(
                                tooltip: app.tr('له لېسته لرې کول'),
                                onPressed: _saving ? null : () => _removeWord(word),
                                icon: const Icon(Icons.close),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              app.tr(
                'دا لېست ستاسې له حساب سره همغږي کېږي او په ټولو وسیلو کې کار کوي.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
