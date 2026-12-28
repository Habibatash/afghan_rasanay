import 'app_utils.dart' show showAppSnackBar;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'app_utils.dart' show AppLanguage, formatCompactRelativeTime, tr;
import 'dm_features.dart' show DmPinLockScreen;
import 'disk_image_cache.dart';
import 'group_dm.dart';

const Color _chatBlue = Color(0xFF1D9BF0);
const FlutterSecureStorage _chatSecureStorage = FlutterSecureStorage();

String _chatText(String ps, String fa, String en, {String? ar, String? ur}) {
  final language = AppLanguage.current;
  if (language == 'en') return en;
  if (language == 'fa' || language == 'prs') return fa;
  if (language == 'ar') return ar ?? en;
  if (language == 'ur') return ur ?? en;
  return ps;
}

Map<String, dynamic> _chatMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

String _chatStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final result = value.toString().trim();
  return result.isEmpty ? fallback : result;
}

int _chatInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _chatYes(dynamic value) =>
    value == true || value == 1 || value?.toString() == '1';

String _chatName(Map<String, dynamic> user) =>
    _chatStr(user['n'], _chatStr(user['name'], _chatStr(user['h'], 'کارن')));

String _chatHandle(Map<String, dynamic> user) =>
    _chatStr(user['h'], _chatStr(user['handle']));

String _chatId(Map<String, dynamic> chat) {
  final isGroup = _chatStr(chat['type']) == 'group';
  return (isGroup ? 'group:' : 'dm:') +
      _chatStr(isGroup ? chat['id'] : _chatMap(chat['user'])['id']);
}

Widget _chatBottomNavigationBar(BuildContext context, ValueChanged<int> onSelectTab) {
  if (MediaQuery.viewInsetsOf(context).bottom > 0) return const SizedBox.shrink();
  return SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 4),
    child: NavigationBar(
      height: 52,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      elevation: 0,
      selectedIndex: 4,
      onDestinationSelected: onSelectTab,
      destinations: [
        NavigationDestination(icon: const Icon(Icons.home_outlined, size: 24), selectedIcon: const Icon(Icons.home_rounded, size: 25), label: _chatText('کور', 'خانه', 'Home')),
        NavigationDestination(icon: const Icon(Icons.search_rounded, size: 24), selectedIcon: const Icon(Icons.search_rounded, size: 25), label: _chatText('کشف', 'جستجو', 'Search')),
        NavigationDestination(icon: const Icon(Icons.video_library_outlined, size: 24), selectedIcon: const Icon(Icons.video_library_rounded, size: 25), label: _chatText('ویډیوګانې', 'ویدیوها', 'Videos')),
        NavigationDestination(icon: const Icon(Icons.notifications_none_rounded, size: 24), selectedIcon: const Icon(Icons.notifications_rounded, size: 25), label: _chatText('خبرتیاوې', 'اعلان‌ها', 'Notifications')),
        NavigationDestination(icon: const Icon(Icons.mail_outline_rounded, size: 24), selectedIcon: const Icon(Icons.mail_rounded, size: 25), label: _chatText('چټ', 'گپ', 'Chat')),
      ],
    ),
  );
}

String _chatArchivedKey(String userId) => 'chat_archived_' + userId;
String _chatSettingKey(String userId, String name) =>
    'chat_setting_' + userId + '_' + name;
String _chatPinKey(String userId) => 'chat_pin_v1_' + userId;

Color _chatVerifiedColor(Map<String, dynamic> user) {
  final tier = _chatStr(user['verified_tier'], 'blue').toLowerCase();
  if (tier == 'gold') return const Color(0xFFE5AD35);
  if (tier == 'gray') return const Color(0xFF8B98A5);
  return _chatBlue;
}

Widget _chatAvatar(
  BuildContext context,
  RasanayApi api,
  Map<String, dynamic> user, {
  double size = 48,
  bool group = false,
}) {
  final avatar = _chatStr(user['avatar']);
  return CircleAvatar(
    radius: size / 2,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    backgroundImage: avatar.isNotEmpty
        ? diskCachedImageProvider(api.imageUrl(avatar))
        : null,
    child: avatar.isEmpty
        ? Icon(
            group ? Icons.groups_rounded : Icons.person_rounded,
            size: size * .52,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          )
        : null,
  );
}

Widget _chatVerifiedName(
  BuildContext context,
  Map<String, dynamic> user, {
  TextStyle? style,
  int maxLines = 1,
}) {
  final verified = _chatYes(user['v']) || _chatYes(user['verified']);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          _chatName(user),
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style ?? const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      if (verified) ...[
        const SizedBox(width: 4),
        Icon(
          Icons.verified_rounded,
          size: 15,
          color: _chatVerifiedColor(user),
        ),
      ],
    ],
  );
}

enum _ChatFilter { all, unread, private, groups }

class ChatExperiencePage extends StatefulWidget {
  const ChatExperiencePage({
    super.key,
    required this.api,
    required this.userId,
    required this.currentUser,
    required this.onRead,
    required this.onOpenDm,
    required this.onProfile,
    required this.onSelectTab,
  });

  final RasanayApi api;
  final String userId;
  final Map<String, dynamic> currentUser;
  final Future<void> Function() onRead;
  final Future<void> Function(Map<String, dynamic> user) onOpenDm;
  final ValueChanged<String> onProfile;
  final ValueChanged<int> onSelectTab;

  @override
  State<ChatExperiencePage> createState() => _ChatExperiencePageState();
}

class _ChatExperiencePageState extends State<ChatExperiencePage> {
  List<dynamic> _allChats = [];
  Set<String> _archived = <String>{};
  bool _loading = true;
  bool _pinLoading = true;
  String? _error;
  String _query = '';
  _ChatFilter _filter = _ChatFilter.all;
  String? _pinHash;
  bool _pinUnlocked = false;

  @override
  void initState() {
    super.initState();
    _loadLocalState();
    _loadChats();
    _loadPinState();
  }

  Future<void> _loadLocalState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final values = prefs.getStringList(_chatArchivedKey(widget.userId)) ?? [];
      if (mounted) setState(() => _archived = values.toSet());
    } catch (_) {}
  }

  Future<void> _loadPinState({bool preserveSession = false}) async {
    String? saved;
    final pattern = RegExp(r'^v1:[a-f0-9]{32}:[a-f0-9]{64}$');
    try {
      saved = await _chatSecureStorage.read(key: _chatPinKey(widget.userId));
    } catch (_) {}
    if (saved == null || !pattern.hasMatch(saved)) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final legacy = prefs.getString('dm_pin_hash_' + widget.userId);
        if (legacy != null && pattern.hasMatch(legacy)) {
          saved = legacy;
          try {
            await _chatSecureStorage.write(key: _chatPinKey(widget.userId), value: legacy);
            await prefs.remove('dm_pin_hash_' + widget.userId);
          } catch (_) {}
        }
      } catch (_) {}
    }
    if (saved == null || !pattern.hasMatch(saved)) {
      try {
        final remote = _chatStr((await widget.api.dmPinHash())['dm_pin_hash']);
        if (pattern.hasMatch(remote)) {
          saved = remote;
          try {
            await _chatSecureStorage.write(key: _chatPinKey(widget.userId), value: remote);
          } catch (_) {}
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final hasPin = saved != null && pattern.hasMatch(saved);
    setState(() {
      _pinHash = hasPin ? saved : null;
      _pinLoading = false;
      _pinUnlocked = !hasPin || (preserveSession && _pinUnlocked);
    });
    if (!hasPin || _pinUnlocked) {
      DmPinLockScreen.markUnlocked(widget.userId);
    } else {
      DmPinLockScreen.clearUnlocked(widget.userId);
    }
  }

  Future<void> _loadChats() async {
    final cached = widget.api.swr['chats'];
    if (cached is List) {
      _allChats = List<dynamic>.from(cached);
      if (mounted) setState(() => _loading = false);
    }
    try {
      final values = await widget.api.chats();
      widget.api.swr['chats'] = values;
      if (mounted) {
        setState(() {
          _allChats = values;
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  List<dynamic> get _visibleChats {
    final q = _query.trim().toLowerCase();
    return _allChats.where((raw) {
      final chat = _chatMap(raw);
      if (_archived.contains(_chatId(chat))) return false;
      final isGroup = _chatStr(chat['type']) == 'group';
      final unread = _chatInt(chat['unread']) > 0;
      if (_filter == _ChatFilter.unread && !unread) return false;
      if (_filter == _ChatFilter.private && isGroup) return false;
      if (_filter == _ChatFilter.groups && !isGroup) return false;
      if (q.isEmpty) return true;
      final user = _chatMap(chat['user']);
      final searchable = isGroup
          ? _chatStr(chat['title']) + ' ' + _chatStr(chat['last'])
          : _chatName(user) + ' ' + _chatHandle(user) + ' ' + _chatStr(chat['last']);
      return searchable.toLowerCase().contains(q);
    }).toList();
  }

  String _filterLabel(_ChatFilter value) {
    switch (value) {
      case _ChatFilter.unread:
        return _chatText('نالوستل شوي', 'خوانده‌نشده', 'Unread');
      case _ChatFilter.private:
        return _chatText('خصوصي', 'خصوصی', 'Private');
      case _ChatFilter.groups:
        return _chatText('ګروپونه', 'گروه‌ها', 'Groups');
      case _ChatFilter.all:
        return _chatText('ټول', 'همه', 'All');
    }
  }

  void _showNotice(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message);
  }

  Future<void> _selectFilter(_ChatFilter value) async {
    setState(() => _filter = value);
  }

  Future<void> _markAllRead() async {
    final unread = _allChats
        .map(_chatMap)
        .where((chat) => _chatInt(chat['unread']) > 0)
        .toList();
    if (unread.isEmpty) {
      _showNotice(_chatText('ټول پیغامونه لوستل شوي دي.', 'همه پیام‌ها خوانده شده‌اند.', 'All messages are already read.'));
      return;
    }
    try {
      for (final chat in unread) {
        if (_chatStr(chat['type']) == 'group') {
          await widget.api.groupThread(_chatStr(chat['id']), limit: 1);
        } else {
          final user = _chatMap(chat['user']);
          final id = _chatStr(user['id']);
          if (id.isNotEmpty) await widget.api.thread(id, limit: 1);
        }
      }
      await widget.api.markMessagesRead();
      await widget.onRead();
      await _loadChats();
      _showNotice(_chatText('ټول پیغامونه د لوستل شوو په توګه وټاکل شول.', 'همه پیام‌ها خوانده‌شده علامت‌گذاری شدند.', 'All messages marked as read.'));
    } catch (error) {
      _showNotice(error.toString());
    }
  }

  // ignore: unused_element
  Future<void> _archive(Map<String, dynamic> chat) async {
    final key = _chatId(chat);
    final next = <String>{..._archived, key};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_chatArchivedKey(widget.userId), next.toList());
      if (mounted) setState(() => _archived = next);
    } catch (_) {
      _showNotice(_chatText('چټ ارشیف نه شو.', 'گفتگو بایگانی نشد.', 'Could not archive this chat.'));
    }
  }

  Future<void> _forgotPin() async {
    final code = TextEditingController();
    final first = TextEditingController();
    final second = TextEditingController();
    String? dialogError;
    try {
      final result = await widget.api.sendDmPinResetCode();
      final hint = _chatStr(result['email_hint']);
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(_chatText('پټ کوډ بېرته جوړول', 'بازیابی رمز', 'Reset passcode')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hint.isEmpty
                        ? _chatText('ستاسې برېښنالیک ته ۶ عددي کوډ ولېږل شو.', 'کد ۶ رقمی به ایمیل شما فرستاده شد.', 'A 6-digit code was sent to your email.')
                        : _chatText('کوډ دې برېښنالیک ته ولېږل شو: ', 'کد به این ایمیل فرستاده شد: ', 'A code was sent to: ') + hint,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: code,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    maxLength: 6,
                    decoration: InputDecoration(labelText: _chatText('۶ عددي کوډ', 'کد ۶ رقمی', '6-digit code'), counterText: ''),
                  ),
                  TextField(
                    controller: first,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    maxLength: 4,
                    obscureText: true,
                    decoration: InputDecoration(labelText: _chatText('نوی ۴ عددي پټ کوډ', 'رمز جدید ۴ رقمی', 'New 4-digit passcode'), counterText: ''),
                  ),
                  TextField(
                    controller: second,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    maxLength: 4,
                    obscureText: true,
                    decoration: InputDecoration(labelText: _chatText('پټ کوډ بیا ولیکئ', 'تکرار رمز', 'Confirm passcode'), counterText: ''),
                  ),
                  if (dialogError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(dialogError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_chatText('لغوه', 'لغو', 'Cancel'))),
              FilledButton(
                onPressed: () {
                  final validCode = RegExp(r'^[0-9]{6}$').hasMatch(code.text.trim());
                  final validPins = RegExp(r'^[0-9]{4}$').hasMatch(first.text) &&
                      first.text == second.text;
                  if (!validCode || !validPins) {
                    setDialogState(() => dialogError = _chatText('کوډ او دواړه ۴ عددي پټ کوډونه سم ولیکئ.', 'کد و هر دو رمز ۴ رقمی را درست وارد کنید.', 'Enter the valid 6-digit code and matching 4-digit passcodes.'));
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: Text(_chatText('بدلول', 'تغییر', 'Reset')),
              ),
            ],
          ),
        ),
      );
      if (accepted != true) return;
      final random = math.Random.secure();
      final salt = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      final hash = 'v1:' + salt + ':' + _chatPinDigest(first.text, widget.userId, salt);
      await widget.api.resetDmPinWithCode(code.text.trim(), hash);
      await _chatSecureStorage.write(key: _chatPinKey(widget.userId), value: hash);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('dm_pin_hash_' + widget.userId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _pinHash = hash;
        _pinUnlocked = true;
      });
      DmPinLockScreen.markUnlocked(widget.userId);
    } catch (failure) {
      if (mounted) {
        showAppSnackBar(context, failure.toString());
      }
    } finally {
      code.dispose();
      first.dispose();
      second.dispose();
    }
  }

  Future<void> _openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatSettingsPage(
          api: widget.api,
          userId: widget.userId,
          onSelectTab: widget.onSelectTab,
        ),
      ),
    );
    await _loadPinState(preserveSession: true);
  }

  Future<void> _openRequests() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRequestsPage(
          onChangeSettings: _openSettings,
          onSelectTab: widget.onSelectTab,
        ),
      ),
    );
  }

  Future<void> _openNewMessage() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatNewMessagePage(
          api: widget.api,
          userId: widget.userId,
          onSelectTab: widget.onSelectTab,
          onOpenDm: (user) async {
            await widget.onOpenDm(user);
            await _loadChats();
          },
          onOpenGroup: (group) async {
            await _openGroup(group);
          },
        ),
      ),
    );
    await _loadChats();
  }

  Future<void> _openGroup(Map<String, dynamic> group) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupDmPage(
          api: widget.api,
          groupId: _chatStr(group['id']),
          title: _chatStr(group['title'], _chatText('ګروپ', 'گروه', 'Group')),
          userId: widget.userId,
        ),
      ),
    );
    await _loadChats();
  }

  Widget _filterPill() {
    return PopupMenuButton<Object>(
      tooltip: _chatText('د چټ فلټر', 'فیلتر گفتگو', 'Chat filter'),
      onSelected: (value) {
        if (value == 'requests') {
          _openRequests();
        } else if (value == 'settings') {
          _openSettings();
        } else if (value == 'read') {
          _markAllRead();
        } else if (value is _ChatFilter) {
          _selectFilter(value);
        }
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: Theme.of(context).colorScheme.surface,
      itemBuilder: (context) => [
        _filterItem(_ChatFilter.all, Icons.all_inbox_rounded),
        _filterItem(_ChatFilter.unread, Icons.mark_chat_unread_outlined),
        _filterItem(_ChatFilter.private, Icons.person_outline_rounded),
        _filterItem(_ChatFilter.groups, Icons.groups_outlined),
        PopupMenuItem<Object>(
          value: 'requests',
          child: _menuLabel(Icons.mail_outline_rounded, _chatText('د پیغام غوښتنې', 'درخواست‌ها', 'Message requests')),
        ),
        PopupMenuItem<Object>(
          value: 'settings',
          child: _menuLabel(Icons.settings_outlined, _chatText('تنظیمات', 'تنظیمات', 'Settings')),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<Object>(
          value: 'read',
          child: _menuLabel(Icons.done_all_rounded, _chatText('ټول لوستل شوي په نښه کول', 'علامت‌گذاری همه به‌عنوان خوانده‌شده', 'Mark all as read')),
        ),
      ],
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(13, 8, 11, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Theme.of(context).dividerColor),
          color: Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _filterLabel(_filter),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<Object> _filterItem(_ChatFilter value, IconData icon) {
    return PopupMenuItem<Object>(
      value: value,
      child: _menuLabel(icon, _filterLabel(value)),
    );
  }

  Widget _menuLabel(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 19, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(child: Text(title)),
      ],
    );
  }

  Future<void> _setDmReadState(Map<String, dynamic> chat, {required bool unread}) async {
    final peerId = _chatStr(_chatMap(chat['user'])['id']);
    if (peerId.isEmpty) return;
    try {
      await widget.api.setDmThreadRead(peerId, unread: unread);
      await _loadChats();
      _showNotice(unread
          ? _chatText('خبرې نالولوستل شوې وټاکل شوې.', 'گفتگو خوانده‌نشده علامت خورد.', 'Conversation marked unread.',
              ar: 'تم تحديد المحادثة كغير مقروءة.', ur: 'گفتگو کو ان پڑھ نشان زد کر دیا گیا۔')
          : _chatText('خبرې لوستل شوې وټاکل شوې.', 'گفتگو خوانده‌شده وټاکل شوه.', 'Conversation marked read.',
              ar: 'تم تحديد المحادثة كمقروءة.', ur: 'گفتگو کو پڑھا ہوا نشان زد کر دیا گیا۔'));
    } catch (error) {
      _showNotice(error.toString());
    }
  }

  Widget _chatRow(Map<String, dynamic> chat) {
    final isGroup = _chatStr(chat['type']) == 'group';
    final user = _chatMap(chat['user']);
    final unread = _chatInt(chat['unread']) > 0;
    final timestamp = formatCompactRelativeTime(chat['t']);
    final preview = _chatStr(
      chat['last'],
      isGroup
          ? _chatText('ګروپي خبرې پیل کړئ', 'گفتگوی گروهی را آغاز کنید', 'Start the group conversation')
          : _chatText('پیغام واستوئ', 'پیامی بفرستید', 'Send a message'),
    );
    final name = isGroup
        ? _chatStr(chat['title'], _chatText('ګروپ', 'گروه', 'Group'))
        : _chatName(user);
    return InkWell(
      onTap: () async {
        if (isGroup) {
          await _openGroup(chat);
        } else {
          await widget.onOpenDm(user);
          await _loadChats();
        }
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 16, 14),
        child: Row(
          children: [
            _chatAvatar(
              context,
              widget.api,
              isGroup ? <String, dynamic>{'n': name} : user,
              size: 58,
              group: isGroup,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _chatVerifiedName(
                    context,
                    isGroup ? <String, dynamic>{'n': name} : user,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.25,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (timestamp.isNotEmpty)
                  Text(
                    timestamp,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                const SizedBox(height: 7),
                if (unread)
                  const DecoratedBox(
                    decoration: BoxDecoration(color: _chatBlue, shape: BoxShape.circle),
                    child: SizedBox(width: 7, height: 7),
                  ),
              ],
            ),
            if (!isGroup)
              PopupMenuButton<String>(
                tooltip: _chatText('د خبرو انتخابونه', 'گزینه‌های گفتگو', 'Conversation actions',
                    ar: 'خيارات المحادثة', ur: 'گفتگو کے اختیارات'),
                padding: EdgeInsets.zero,
                iconSize: 19,
                onSelected: (value) => _setDmReadState(chat, unread: value == 'unread'),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: unread ? 'read' : 'unread',
                    child: Text(unread
                        ? _chatText('د لوستل شوي په توګه نښه', 'علامت‌گذاری به‌عنوان خوانده‌شده', 'Mark as read',
                            ar: 'تحديد كمقروء', ur: 'پڑھا ہوا نشان زد کریں')
                        : _chatText('د نه لوستل شوي په توګه نښه', 'علامت‌گذاری به‌عنوان خوانده‌نشده', 'Mark as unread',
                            ar: 'تحديد كغير مقروء', ur: 'ان پڑھ نشان زد کریں')),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(.65)),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_pinLoading) {
      return const SafeArea(
        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (_pinHash != null && !_pinUnlocked) {
      return SafeArea(
        child: _ChatPinGate(
          onForgot: _forgotPin,
          onUnlock: (pin) async {
            final parts = _pinHash!.split(':');
            final digest = _chatPinDigest(pin, widget.userId, parts[1]);
            if ('v1:' + parts[1] + ':' + digest != _pinHash) return false;
            if (!mounted) return false;
            setState(() => _pinUnlocked = true);
            DmPinLockScreen.markUnlocked(widget.userId);
            return true;
          },
        ),
      );
    }

    final visible = _visibleChats;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 16, 9),
            child: SizedBox(
              height: 54,
              child: Row(
                children: [
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => widget.onProfile(_chatHandle(widget.currentUser)),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _chatAvatar(context, widget.api, widget.currentUser, size: 42),
                        Positioned(
                          left: -2,
                          top: 2,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _chatBlue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        _chatText('چټ', 'گپ', 'Chat'),
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.3),
                      ),
                    ),
                  ),
                  _filterPill(),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 9),
            child: TextField(
              textDirection: AppLanguage.direction,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: _chatText('پیغامونه ولټوئ', 'جستجوی گفتگوها', 'Search messages'),
                prefixIcon: const Icon(Icons.search_rounded, size: 21),
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.6),
                contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading && _allChats.isEmpty
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _error != null && _allChats.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton.tonal(
                                onPressed: _loadChats,
                                child: Text(_chatText('بیا هڅه', 'تلاش دوباره', 'Try again')),
                              ),
                            ],
                          ),
                        ),
                      )
                    : visible.isEmpty
                        ? _emptyState(
                            icon: _filter == _ChatFilter.unread ? Icons.mark_chat_read_outlined : Icons.forum_outlined,
                            title: _filter == _ChatFilter.unread
                                ? _chatText('نه لوستل شوي پیغامونه شته', 'پیام خوانده‌نشده‌ای نیست', 'No unread messages')
                                : _query.isNotEmpty
                                    ? _chatText('پایله ونه موندل شوه', 'نتیجه‌ای پیدا نشد', 'No results found')
                                    : _chatText('تر اوسه چټ نشته', 'هنوز گفتگویی ندارید', 'No chats yet'),
                            subtitle: _filter == _ChatFilter.unread
                                ? _chatText('ټول پیغامونه مو لوستي دي.', 'همه پیام‌ها را خوانده‌اید.', 'You are all caught up.')
                                : _chatText('له نوي پیغام څخه خبرې پیل کړئ.', 'با ارسال پیام تازه گفتگو را آغاز کنید.', 'Start a conversation with a new message.'),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadChats,
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 104),
                              itemCount: visible.length,
                              itemBuilder: (context, index) => _chatRow(_chatMap(visible[index])),
                            ),
                          ),
          ),
          Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 0, 14),
              child: FloatingActionButton(
                heroTag: 'chat-new-message',
                backgroundColor: _chatBlue,
                foregroundColor: Colors.white,
                elevation: 4,
                onPressed: _openNewMessage,
                tooltip: _chatText('نوی پیغام', 'پیام جدید', 'New Message'),
                child: const Icon(Icons.add_comment_rounded, size: 29),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _chatPinDigest(String pin, String userId, String salt) {
  return sha256.convert(
    utf8.encode('afghan-rasanay-dm-pin-v1:' + userId + ':' + salt + ':' + pin),
  ).toString();
}

class _ChatPinGate extends StatefulWidget {
  const _ChatPinGate({required this.onUnlock, required this.onForgot});
  final Future<bool> Function(String pin) onUnlock;
  final VoidCallback onForgot;

  @override
  State<_ChatPinGate> createState() => _ChatPinGateState();
}

class _ChatPinGateState extends State<_ChatPinGate> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;


  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pin.text.length != 4 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.onUnlock(_pin.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) {
        _pin.clear();
        _error = _chatText('پټ کوډ ناسم دی.', 'رمز نادرست است.', 'Incorrect passcode.');
      }
    });
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 46, color: _chatBlue),
                const SizedBox(height: 14),
                Text(
                  _chatText('د چټ پټ کوډ', 'رمز گفتگو', 'Chat passcode'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  _chatText('د خپلو خبرو د پرانیستلو لپاره ۴ عددي کوډ ولیکئ.', 'برای بازکردن گفتگوها رمز ۴ رقمی را وارد کنید.', 'Enter your 4-digit passcode to open chats.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _pin,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  obscureText: true,
                  maxLength: 4,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: '••••',
                    counterText: '',
                    errorText: _error,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_chatText('پرانیستل', 'بازکردن', 'Unlock')),
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : widget.onForgot,
                  child: Text(_chatText('پټ کوډ مو هېر شوی؟', 'رمز را فراموش کرده‌اید؟', 'Forgot passcode?')),
                ),
              ],
            ),
          ),
        ),
      );
}

class ChatNewMessagePage extends StatefulWidget {
  const ChatNewMessagePage({
    super.key,
    required this.api,
    required this.userId,
    required this.onSelectTab,
    required this.onOpenDm,
    required this.onOpenGroup,
  });
  final RasanayApi api;
  final String userId;
  final ValueChanged<int> onSelectTab;
  final Future<void> Function(Map<String, dynamic> user) onOpenDm;
  final Future<void> Function(Map<String, dynamic> group) onOpenGroup;

  @override
  State<ChatNewMessagePage> createState() => _ChatNewMessagePageState();
}

class _ChatNewMessagePageState extends State<ChatNewMessagePage> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<dynamic> _users = [];
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    final request = ++_requestId;
    final term = value.trim();
    if (term.isEmpty) {
      setState(() {
        _users = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final result = await widget.api.search(term, 'people');
        if (!mounted || request != _requestId) return;
        setState(() {
          _users = result['items'] is List ? List<dynamic>.from(result['items']) : [];
          _loading = false;
        });
      } catch (error) {
        if (!mounted || request != _requestId) return;
        setState(() {
          _loading = false;
          _error = error.toString();
          _users = [];
        });
      }
    });
  }

  Future<void> _selectUser(Map<String, dynamic> user) async {
    Navigator.pop(context);
    await widget.onOpenDm(user);
  }

  Future<void> _createGroup() async {
    final group = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatCreateGroupPage(
          api: widget.api,
          onSelectTab: widget.onSelectTab,
        ),
      ),
    );
    if (group == null || !mounted) return;
    Navigator.pop(context);
    await widget.onOpenGroup(group);
  }

  Future<void> _openRequests() => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRequestsPage(
            onSelectTab: widget.onSelectTab,
            onChangeSettings: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ChatSettingsPage(
                  api: widget.api,
                  userId: widget.userId,
                  onSelectTab: widget.onSelectTab,
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: _chatText('شاته', 'بازگشت', 'Back'),
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(_chatText('نوی پیغام', 'پیام جدید', 'New Message')),
          actions: [
            TextButton(
              onPressed: _openRequests,
              child: Text(_chatText('غوښتنې', 'درخواست‌ها', 'Requests')),
            ),
            const SizedBox(width: 7),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 18, 8),
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.72),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: TextField(
                    controller: _search,
                    autofocus: true,
                    onChanged: _searchChanged,
                    textDirection: _search.text.trim().startsWith('@')
                        ? TextDirection.ltr
                        : AppLanguage.direction,
                    textAlign: _search.text.trim().startsWith('@')
                        ? TextAlign.left
                        : (AppLanguage.direction == TextDirection.rtl ? TextAlign.right : TextAlign.left),
                    decoration: InputDecoration(
                      hintText: _chatText(
                        'ته: نوم، @کارن نوم یا شمېره',
                        'به: نام، @نام‌کاربری یا شماره',
                        'To: name, @handle or phone number',
                      ),
                      hintStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 15,
                      ),
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 14),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
              InkWell(
                onTap: _createGroup,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.groups_2_outlined,
                          size: 27,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _chatText('ګروپ جوړ کړئ', 'ایجاد گروه', 'Create group'),
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Icon(
                        Icons.chevron_left_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                    : _error != null
                        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                        : _users.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Text(
                                    _search.text.trim().isEmpty
                                        ? _chatText('د خلکو د موندلو لپاره نوم یا @کارن نوم ولیکئ.', 'برای یافتن افراد نام یا @نام‌کاربری را بنویسید.', 'Search for a name or @handle.')
                                        : _chatText('کارن ونه موندل شو.', 'کاربری پیدا نشد.', 'No users found.'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                itemCount: _users.length,
                                itemBuilder: (context, index) {
                                  final user = _chatMap(_users[index]);
                                  final handle = _chatHandle(user);
                                  return InkWell(
                                    onTap: () => _selectUser(user),
                                    child: Padding(
                                      padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 18, 10),
                                      child: Row(
                                        children: [
                                          _chatAvatar(context, widget.api, user, size: 54),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                _chatVerifiedName(
                                                  context,
                                                  user,
                                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                                ),
                                                if (handle.isNotEmpty) ...[
                                                  const SizedBox(height: 3),
                                                  Directionality(
                                                    textDirection: TextDirection.ltr,
                                                    child: Align(
                                                      alignment: AlignmentDirectional.centerStart,
                                                      child: Text(
                                                        '@' + handle,
                                                        style: TextStyle(
                                                          fontSize: 13.5,
                                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _chatBottomNavigationBar(context, widget.onSelectTab),
      );
}

class ChatCreateGroupPage extends StatefulWidget {
  const ChatCreateGroupPage({
    super.key,
    required this.api,
    required this.onSelectTab,
  });
  final RasanayApi api;
  final ValueChanged<int> onSelectTab;

  @override
  State<ChatCreateGroupPage> createState() => _ChatCreateGroupPageState();
}

class _ChatCreateGroupPageState extends State<ChatCreateGroupPage> {
  final _search = TextEditingController();
  final _title = TextEditingController();
  Timer? _debounce;
  List<dynamic> _users = [];
  final List<Map<String, dynamic>> _selected = [];
  bool _loading = false;
  bool _creating = false;
  String? _error;
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _title.dispose();
    super.dispose();
  }

  bool _isSelected(Map<String, dynamic> user) =>
      _selected.any((item) => _chatStr(item['id']) == _chatStr(user['id']));

  void _searchChanged(String value) {
    _debounce?.cancel();
    final request = ++_requestId;
    final term = value.trim();
    if (term.isEmpty) {
      setState(() {
        _users = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final result = await widget.api.search(term, 'people');
        if (!mounted || request != _requestId) return;
        setState(() {
          _users = result['items'] is List ? List<dynamic>.from(result['items']) : [];
          _loading = false;
        });
      } catch (error) {
        if (!mounted || request != _requestId) return;
        setState(() {
          _loading = false;
          _error = error.toString();
          _users = [];
        });
      }
    });
  }

  void _toggleUser(Map<String, dynamic> user) {
    final id = _chatStr(user['id']);
    if (id.isEmpty) return;
    setState(() {
      if (_isSelected(user)) {
        _selected.removeWhere((item) => _chatStr(item['id']) == id);
      } else if (_selected.length < 49) {
        _selected.add(user);
      }
    });
  }

  Future<void> _done() async {
    final title = _title.text.trim();
    final ids = _selected.map((u) => _chatStr(u['id'])).where((id) => id.isNotEmpty).toList();
    if (title.isEmpty || ids.isEmpty || _creating) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final result = await widget.api.createGroup(title: title, memberIds: ids);
      if (!mounted) return;
      Navigator.pop(context, _chatMap(result['group']));
    } catch (error) {
      if (mounted) {
        setState(() {
          _creating = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_chatText('ګروپ جوړ کړئ', 'ایجاد گروه', 'Create group'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text(
                _chatText('غړي ورزیات کړئ', 'افزودن اعضا', 'Add members'),
                style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _creating || _selected.isEmpty || _title.text.trim().isEmpty ? null : _done,
              child: _creating
                  ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_chatText('انجام', 'انجام شد', 'Done'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 18, 7),
                child: Container(
                  height: 53,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.72),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: TextField(
                    controller: _search,
                    onChanged: _searchChanged,
                    textDirection: _search.text.trim().startsWith('@') ? TextDirection.ltr : AppLanguage.direction,
                    decoration: InputDecoration(
                      hintText: _chatText('جستجو', 'جستجو', 'Search'),
                      prefixIcon: const Icon(Icons.search_rounded, size: 22),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 5, 18, 7),
                child: Container(
                  height: 53,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.72),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: TextField(
                    controller: _title,
                    maxLength: 80,
                    onChanged: (_) => setState(() {}),
                    textDirection: AppLanguage.direction,
                    decoration: InputDecoration(
                      hintText: _chatText('د ګروپ نوم', 'نام گروه', 'Group name'),
                      prefixIcon: const Icon(Icons.edit_outlined, size: 21),
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              if (_selected.isNotEmpty)
                SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 16, 6),
                    itemCount: _selected.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final user = _selected[index];
                      return Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(7, 4, 9, 4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.8),
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _chatAvatar(context, widget.api, user, size: 30),
                            const SizedBox(width: 7),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 105),
                              child: Text(_chatName(user), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 5),
                            InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _toggleUser(user),
                              child: const Padding(padding: EdgeInsets.all(2), child: Icon(Icons.close_rounded, size: 15)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                    : _users.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(26),
                              child: Text(
                                _chatText('د غړو د ټاکلو لپاره خلک ولټوئ.', 'برای انتخاب اعضا افراد را جستجو کنید.', 'Search for people to add to the group.'),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _users.length,
                            itemBuilder: (context, index) {
                              final user = _chatMap(_users[index]);
                              final selected = _isSelected(user);
                              final handle = _chatHandle(user);
                              return InkWell(
                                onTap: () => _toggleUser(user),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 18, 10),
                                  child: Row(
                                    children: [
                                      _chatAvatar(context, widget.api, user, size: 54),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            _chatVerifiedName(context, user, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                                            if (handle.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Directionality(
                                                textDirection: TextDirection.ltr,
                                                child: Align(
                                                  alignment: AlignmentDirectional.centerStart,
                                                  child: Text('@' + handle, style: TextStyle(fontSize: 13.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Container(
                                        width: 23,
                                        height: 23,
                                        decoration: BoxDecoration(
                                          color: selected ? Colors.black : Colors.transparent,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: selected ? Colors.black : Theme.of(context).colorScheme.outline,
                                            width: selected ? 0 : 1.6,
                                          ),
                                        ),
                                        child: selected ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _chatBottomNavigationBar(context, widget.onSelectTab),
      );
}

class ChatRequestsPage extends StatefulWidget {
  const ChatRequestsPage({
    super.key,
    required this.onChangeSettings,
    required this.onSelectTab,
  });
  final VoidCallback onChangeSettings;
  final ValueChanged<int> onSelectTab;

  @override
  State<ChatRequestsPage> createState() => _ChatRequestsPageState();
}

class _ChatRequestsPageState extends State<ChatRequestsPage> {
  bool _other = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded)),
          title: Text(
            _chatText('د پیغام غوښتنې', 'درخواست‌های پیام', 'Message requests'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          actions: [
            TextButton(
              onPressed: () => setState(() => _other = !_other),
              child: Text(
                _other ? _chatText('غوښتنې', 'درخواست‌ها', 'Requests') : _chatText('نور موارد', 'سایر موارد', 'Other'),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.42),
                padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 22, 17),
                child: Column(
                  children: [
                    Text(
                      _other
                          ? _chatText('فلټر شوي پیغامونه دلته ښکاري.', 'پیام‌های فیلترشده در اینجا نمایش داده می‌شوند.', 'Filtered messages appear here.')
                          : _chatText('تاسو اوس مهال نوې د پیغام غوښتنې نه شئ ترلاسه کولای.', 'در حال حاضر نمی‌توانید درخواست پیام جدید دریافت کنید.', 'You cannot receive new message requests right now.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14, height: 1.45),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: widget.onChangeSettings,
                      icon: const Icon(Icons.settings_outlined, size: 17),
                      label: Text(_chatText('تنظیمات بدل کړئ', 'تغییر تنظیمات', 'Change settings')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 94,
                          height: 94,
                          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, shape: BoxShape.circle),
                          child: Icon(
                            _other ? Icons.filter_alt_off_outlined : Icons.mark_email_unread_outlined,
                            size: 44,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 23),
                        Text(
                          _other ? _chatText('فلټر شوي پیغامونه نشته', 'پیام فیلترشده‌ای نیست', 'No filtered messages') : _chatText('د پیغام غوښتنې نشته', 'درخواست پیام ندارد', 'No message requests'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          _other
                              ? _chatText('کله چې فلټر شوي پیغامونه ولرئ، دلته به ښکاره شي.', 'وقتی پیام فیلترشده داشته باشید، اینجا نمایش داده می‌شود.', 'When you have filtered messages, they will appear here.')
                              : _chatText('د هغو حسابونو د پیغام غوښتنې دلته ښکاري چې تعقیبوئ یې نه.', 'درخواست پیام از حساب‌هایی که دنبال نمی‌کنید در اینجا نمایش داده می‌شود.', 'Message requests from accounts you do not follow appear here.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _chatBottomNavigationBar(context, widget.onSelectTab),
      );
}

class ChatSettingsPage extends StatelessWidget {
  const ChatSettingsPage({
    super.key,
    required this.api,
    required this.userId,
    required this.onSelectTab,
  });
  final RasanayApi api;
  final String userId;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final sections = <({String key, String title, IconData icon})>[
      (key: 'notifications', title: _chatText('خبرتیاوې', 'آگاه‌سازی‌ها', 'Notifications'), icon: Icons.notifications_none_rounded),
      (key: 'requests', title: _chatText('د پیغام غوښتنې', 'درخواست‌های پیام', 'Message requests'), icon: Icons.mark_chat_unread_outlined),
      (key: 'calls', title: _chatText('غږیز او تصویري زنګونه', 'تماس‌های صوتی و تصویری', 'Audio and video calls'), icon: Icons.videocam_outlined),
      (key: 'passcode', title: _chatText('د چټ پټ کوډ', 'رمز گفتگو', 'Chat passcode'), icon: Icons.lock_outline_rounded),
      (key: 'data', title: _chatText('د معلوماتو کارونه', 'استفاده از داده‌ها', 'Data usage'), icon: Icons.pie_chart_outline_rounded),
      (key: 'storage', title: _chatText('د زېرمه ځای', 'فضای ذخیره‌سازی', 'Storage usage'), icon: Icons.storage_rounded),
      (key: 'history', title: _chatText('د چټ تاریخچه', 'تاریخچه چت', 'Chat history'), icon: Icons.history_rounded),
      (key: 'privacy', title: _chatText('د محرمیت ځانګړنې', 'ویژگی‌های حریم خصوصی', 'Privacy features'), icon: Icons.lock_outline_rounded),
    ];
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded)),
        title: Text(_chatText('د «چټ» تنظیمات', 'تنظیمات «گپ»', 'Chat settings'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 16, bottom: 12),
          itemCount: sections.length,
          itemBuilder: (context, index) {
            final item = sections[index];
            return InkWell(
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => _ChatSettingsSectionPage(
                    api: api,
                    userId: userId,
                    section: item.key,
                    onSelectTab: onSelectTab,
                  ),
                ),
              ),
              child: SizedBox(
                height: 68,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 22, 0),
                  child: Row(
                    children: [
                      Icon(item.icon, size: 25, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(width: 22),
                      Expanded(child: Text(item.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500))),
                      Icon(Icons.chevron_left_rounded, size: 23, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: _chatBottomNavigationBar(context, onSelectTab),
    );
  }
}

class _ChatSettingsSectionPage extends StatefulWidget {
  const _ChatSettingsSectionPage({
    required this.api,
    required this.userId,
    required this.section,
    required this.onSelectTab,
  });
  final RasanayApi api;
  final String userId;
  final String section;
  final ValueChanged<int> onSelectTab;

  @override
  State<_ChatSettingsSectionPage> createState() => _ChatSettingsSectionPageState();
}

class _ChatSettingsSectionPageState extends State<_ChatSettingsSectionPage> {
  bool _loading = true;
  bool _notifications = true;
  bool _calls = true;
  bool _readReceipts = true;
  bool _hasPin = false;
  bool _downloadAll = false;
  String _requestsFrom = 'everyone';
  String _photos = 'wifi';
  String _videos = 'wifi';
  String _documents = 'wifi';
  String _quality = 'standard';
  int _cacheBytes = 0;

  String _pref(String key) => _chatSettingKey(widget.userId, key);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? pin;
      try {
        pin = await _chatSecureStorage.read(key: _chatPinKey(widget.userId));
      } catch (_) {}
      Map<String, dynamic> remote = <String, dynamic>{};
      try {
        remote = await widget.api.settings();
      } catch (_) {}
      final rawNotifications = remote['notifications'];
      final notifications = rawNotifications is Map
          ? Map<String, dynamic>.from(rawNotifications)
          : <String, dynamic>{};
      final privacy = _chatStr(remote['message_privacy'], 'everyone');
      final remoteQuality = _chatStr(remote['chat_data_quality'], 'auto');
      if (!mounted) return;
      setState(() {
        _notifications = notifications.containsKey('messages')
            ? _chatYes(notifications['messages'])
            : prefs.getBool(_pref('notifications')) ?? true;
        _calls = prefs.getBool(_pref('calls')) ?? true;
        _readReceipts = remote.containsKey('read_receipts')
            ? _chatYes(remote['read_receipts'])
            : prefs.getBool(_pref('read_receipts')) ?? true;
        _requestsFrom = privacy == 'followers' ? 'following' : privacy;
        if (!['everyone', 'following', 'nobody'].contains(_requestsFrom)) {
          _requestsFrom = prefs.getString(_pref('requests_from')) ?? 'everyone';
        }
        _photos = prefs.getString(_pref('photos')) ?? 'wifi';
        _videos = prefs.getString(_pref('videos')) ?? 'wifi';
        _documents = prefs.getString(_pref('documents')) ?? 'wifi';
        _quality = remoteQuality == 'high' || remoteQuality == 'data_saver'
            ? remoteQuality
            : prefs.getString(_pref('upload_quality')) ?? 'standard';
        _hasPin = pin != null && RegExp(r'^v1:[a-f0-9]{32}:[a-f0-9]{64}$').hasMatch(pin);
        _downloadAll = prefs.getBool(_pref('download_all_chats')) ?? false;
        _loading = false;
      });
      if (widget.section == 'storage') await _refreshCacheSize();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pref(key), value);
  }

  Future<void> _saveString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pref(key), value);
  }

  Future<void> _saveRemote({bool? notifications, bool? readReceipts, String? requestsFrom, String? quality}) async {
    final current = await widget.api.settings();
    final raw = current['notifications'];
    final nextNotifications = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{'likes': true, 'replies': true, 'follows': true, 'mentions': true, 'reposts': true, 'messages': true};
    if (notifications != null) nextNotifications['messages'] = notifications;
    final nextPrivacy = requestsFrom == null
        ? _chatStr(current['message_privacy'], 'everyone')
        : requestsFrom == 'following' ? 'followers' : requestsFrom;
    final nextQuality = quality == null
        ? _chatStr(current['chat_data_quality'], 'auto')
        : quality == 'standard' ? 'auto' : quality;
    await widget.api.saveSettings({
      ...current,
      'notifications': nextNotifications,
      'message_privacy': nextPrivacy,
      'read_receipts': readReceipts ?? _chatYes(current['read_receipts']),
      'chat_data_quality': nextQuality,
    });
  }

  Future<void> _setPin(bool enabled) async {
    if (!enabled) {
      try {
        await widget.api.setDmPinHash('');
      } catch (error) {
        if (mounted) showAppSnackBar(context, error.toString());
        return;
      }
      await _chatSecureStorage.delete(key: _chatPinKey(widget.userId));
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('dm_pin_hash_' + widget.userId);
      DmPinLockScreen.clearUnlocked(widget.userId);
      if (mounted) setState(() => _hasPin = false);
      return;
    }
    final first = TextEditingController();
    final second = TextEditingController();
    String? error;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(_chatText('۴ عددي پټ کوډ جوړ کړئ', 'رمز ۴ رقمی بسازید', 'Set a 4-digit passcode')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: first, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, maxLength: 4, obscureText: true, decoration: InputDecoration(labelText: _chatText('پټ کوډ', 'رمز', 'Passcode'), counterText: '')),
            TextField(controller: second, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, maxLength: 4, obscureText: true, decoration: InputDecoration(labelText: _chatText('بیا یې ولیکئ', 'تکرار رمز', 'Confirm passcode'), counterText: '')),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_chatText('لغوه', 'لغو', 'Cancel'))),
            FilledButton(
              onPressed: () {
                if (!RegExp(r'^[0-9]{4}$').hasMatch(first.text) || first.text != second.text) {
                  setDialogState(() => error = _chatText('دواړه کوډونه باید یو شان ۴ عددي وي.', 'هر دو رمز باید یکسان و ۴ رقمی باشند.', 'Both entries must be the same 4-digit code.'));
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(_chatText('خوندي کول', 'ذخیره', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (accepted == true) {
      final random = math.Random.secure();
      final salt = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      final hash = 'v1:' + salt + ':' + _chatPinDigest(first.text, widget.userId, salt);
      await _chatSecureStorage.write(key: _chatPinKey(widget.userId), value: hash);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('dm_pin_hash_' + widget.userId);
      try {
        await widget.api.setDmPinHash(hash);
      } catch (failure) {
        if (mounted) showAppSnackBar(context, failure.toString());
      }
      if (mounted) setState(() => _hasPin = true);
    }
    first.dispose();
    second.dispose();
  }

  Future<void> _refreshCacheSize() async {
    try {
      final temp = await getTemporaryDirectory();
      final dir = Directory(temp.path + '/nawa_img_cache');
      var bytes = 0;
      if (await dir.exists()) {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) bytes += await entity.length();
        }
      }
      if (mounted) setState(() => _cacheBytes = bytes);
    } catch (_) {}
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return (bytes / 1024).toStringAsFixed(1) + ' KB';
    return (bytes / (1024 * 1024)).toStringAsFixed(1) + ' MB';
  }

  Future<void> _clearCache() async {
    try {
      final temp = await getTemporaryDirectory();
      final dir = Directory(temp.path + '/nawa_img_cache');
      if (await dir.exists()) {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            try { await entity.delete(); } catch (_) {}
          }
        }
      }
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await _refreshCacheSize();
      if (mounted) showAppSnackBar(context, _chatText('د رسنیو زېرمه پاکه شوه.', 'حافظه رسانه پاک شد.', 'Media cache cleared.'));
    } catch (error) {
      if (mounted) showAppSnackBar(context, error.toString());
    }
  }

  String _title() {
    switch (widget.section) {
      case 'notifications': return _chatText('خبرتیاوې', 'آگاه‌سازی‌ها', 'Notifications');
      case 'requests': return _chatText('د پیغام غوښتنې', 'درخواست‌های پیام', 'Message requests');
      case 'calls': return _chatText('غږیز او تصویري زنګونه', 'تماس‌های صوتی و تصویری', 'Audio and video calls');
      case 'passcode': return _chatText('د چټ پټ کوډ', 'رمز گفتگو', 'Chat passcode');
      case 'data': return _chatText('د معلوماتو کارونه', 'استفاده از داده‌ها', 'Data usage');
      case 'storage': return _chatText('د زېرمه ځای', 'فضای ذخیره‌سازی', 'Storage usage');
      case 'history': return _chatText('د چټ تاریخچه', 'تاریخچه چت', 'Chat history');
      case 'privacy': return _chatText('د محرمیت ځانګړنې', 'ویژگی‌های حریم خصوصی', 'Privacy features');
      default: return _chatText('تنظیمات', 'تنظیمات', 'Settings');
    }
  }

  Widget _line() => Divider(height: 1, indent: 20, endIndent: 20, color: Theme.of(context).dividerColor.withOpacity(.45));

  Widget _choice(String title, String value, ValueChanged<String> onChanged) {
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<String>(
        value: value,
        underline: const SizedBox.shrink(),
        items: [
          DropdownMenuItem(value: 'wifi', child: Text(_chatText('یوازې وای فای', 'فقط وای‌فای', 'Wi-Fi only'))),
          DropdownMenuItem(value: 'all', child: Text(_chatText('وای فای او موبایل', 'وای‌فای و اینترنت همراه', 'Wi-Fi & mobile data'))),
        ],
        onChanged: (next) { if (next != null) onChanged(next); },
      ),
    );
  }

  List<Widget> _items() {
    switch (widget.section) {
      case 'notifications':
        return [
          SwitchListTile.adaptive(
            value: _notifications,
            onChanged: (value) async {
              setState(() => _notifications = value);
              await _saveBool('notifications', value);
              try { await _saveRemote(notifications: value); } catch (e) {
                if (mounted) showAppSnackBar(context, e.toString());
              }
            },
            secondary: const Icon(Icons.notifications_none_rounded),
            title: Text(_chatText('د چټ خبرتیاوې', 'اعلان‌های گفتگو', 'Chat push notifications')),
          ),
        ];
      case 'requests':
        return [
          for (final value in ['everyone', 'following', 'nobody'])
            RadioListTile<String>(
              value: value,
              groupValue: _requestsFrom,
              onChanged: (next) async {
                if (next == null) return;
                setState(() => _requestsFrom = next);
                await _saveString('requests_from', next);
                try { await _saveRemote(requestsFrom: next); } catch (e) {
                  if (mounted) showAppSnackBar(context, e.toString());
                }
              },
              title: Text(
                value == 'everyone'
                    ? _chatText('ټول', 'همه', 'Everyone')
                    : value == 'following'
                        ? _chatText('هغه کسان چې تعقیبوئ', 'افرادی که دنبال می‌کنید', 'People you follow')
                        : _chatText('هېڅوک', 'هیچ‌کس', 'Nobody'),
              ),
            ),
        ];
      case 'calls':
        return [
          SwitchListTile.adaptive(
            value: _calls,
            onChanged: (value) async {
              setState(() => _calls = value);
              await _saveBool('calls', value);
            },
            secondary: const Icon(Icons.videocam_outlined),
            title: Text(_chatText('غږیز او تصویري زنګونه', 'تماس صوتی و تصویری', 'Enable audio and video calls')),
          ),
        ];
      case 'passcode':
        return [
          SwitchListTile.adaptive(
            value: _hasPin,
            onChanged: _setPin,
            secondary: const Icon(Icons.lock_outline_rounded),
            title: Text(_chatText('۴ عددي پټ کوډ', 'رمز ۴ رقمی', '4-digit passcode')),
            subtitle: Text(_chatText('اختیاري؛ په خوندي زېرمه کې ساتل کېږي.', 'اختیاری؛ در حافظه امن دستگاه نگهداری می‌شود.', 'Optional; stored in secure device storage.')),
          ),
        ];
      case 'data':
        return [
          _choice(_chatText('انځورونه', 'عکس‌ها', 'Photos'), _photos, (v) async { setState(() => _photos = v); await _saveString('photos', v); }),
          _line(),
          _choice(_chatText('ویډیوګانې', 'ویدیوها', 'Videos'), _videos, (v) async { setState(() => _videos = v); await _saveString('videos', v); }),
          _line(),
          _choice(_chatText('اسناد', 'اسناد', 'Documents'), _documents, (v) async { setState(() => _documents = v); await _saveString('documents', v); }),
          _line(),
          ListTile(
            title: Text(_chatText('د پورته کولو کیفیت', 'کیفیت بارگذاری', 'Upload quality')),
            trailing: DropdownButton<String>(
              value: _quality,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: 'data_saver', child: Text(_chatText('د معلوماتو سپما', 'صرفه‌جویی داده', 'Data saver'))),
                DropdownMenuItem(value: 'standard', child: Text(_chatText('معیاري', 'معیاری', 'Standard'))),
                DropdownMenuItem(value: 'high', child: Text(_chatText('لوړ', 'بالا', 'High'))),
              ],
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _quality = v);
                await _saveString('upload_quality', v);
                try { await _saveRemote(quality: v); } catch (e) {
                  if (mounted) showAppSnackBar(context, e.toString());
                }
              },
            ),
          ),
        ];
      case 'storage':
        return [
          ListTile(
            leading: const Icon(Icons.storage_rounded),
            title: Text(_chatText('د رسنیو زېرمه', 'حافظه رسانه', 'Media cache')),
            subtitle: Text(_formatBytes(_cacheBytes)),
            trailing: TextButton(onPressed: _clearCache, child: Text(_chatText('پاکول', 'پاک‌کردن', 'Clear'))),
          ),
        ];
      case 'history':
        return [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 22, 20, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_chatText('بشپړه تاریخچه', 'تاریخچه کامل', 'Full history'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 9),
                Text(
                  _chatText('د خپلو ټولو چټونو د تاریخچې کتلو او اداره کولو لپاره دا برخه وکاروئ.', 'از این بخش برای مرور و مدیریت تاریخچه گفتگوهای خود استفاده کنید.', 'Review and manage your complete chat history here.'),
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.45),
                ),
              ],
            ),
          ),
          SwitchListTile.adaptive(
            value: _downloadAll,
            onChanged: (v) async { setState(() => _downloadAll = v); await _saveBool('download_all_chats', v); },
            secondary: const Icon(Icons.download_outlined),
            title: Text(_chatText('ټول چټونه ښکته کول', 'دانلود همه چت‌ها', 'Download all chats')),
          ),
          _line(),
          ListTile(
            leading: const Icon(Icons.check_circle_outline_rounded),
            title: Text(_chatText('چټونه وټاکئ', 'انتخاب چت‌ها', 'Select chats')),
            trailing: const Icon(Icons.chevron_left_rounded),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ChatArchivedChatsPage(api: widget.api, userId: widget.userId, onSelectTab: widget.onSelectTab),
              ),
            ),
          ),
          const SizedBox(height: 25),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 8),
            child: Text(_chatText('ارشیف', 'آرشیو', 'Archive'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.archive_outlined),
            title: Text(_chatText('ارشیف شوي چټونه', 'چت‌های آرشیف‌شده', 'Archived chats')),
            trailing: const Icon(Icons.chevron_left_rounded),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ChatArchivedChatsPage(api: widget.api, userId: widget.userId, onSelectTab: widget.onSelectTab),
              ),
            ),
          ),
        ];
      case 'privacy':
        return [
          SwitchListTile.adaptive(
            value: _readReceipts,
            onChanged: (v) async {
              setState(() => _readReceipts = v);
              await _saveBool('read_receipts', v);
              try { await _saveRemote(readReceipts: v); } catch (e) {
                if (mounted) showAppSnackBar(context, e.toString());
              }
            },
            secondary: const Icon(Icons.done_all_rounded),
            title: Text(_chatText('د لوستلو رسېدونه', 'رسید خواندن پیام', 'Read receipts')),
          ),
        ];
      default:
        return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded)),
        title: Text(_title(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : ListView(padding: const EdgeInsets.only(top: 10, bottom: 22), children: _items()),
      ),
      bottomNavigationBar: _chatBottomNavigationBar(context, widget.onSelectTab),
    );
  }
}

class ChatArchivedChatsPage extends StatefulWidget {
  const ChatArchivedChatsPage({
    super.key,
    required this.api,
    required this.userId,
    required this.onSelectTab,
  });

  final RasanayApi api;
  final String userId;
  final ValueChanged<int> onSelectTab;

  @override
  State<ChatArchivedChatsPage> createState() => _ChatArchivedChatsPageState();
}

class _ChatArchivedChatsPageState extends State<ChatArchivedChatsPage> {
  List<dynamic> _chats = [];
  Set<String> _archived = <String>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        widget.api.chats(),
        SharedPreferences.getInstance(),
      ]);
      final prefs = results[1] as SharedPreferences;
      if (!mounted) return;
      setState(() {
        _chats = results[0] as List<dynamic>;
        _archived = (prefs.getStringList(_chatArchivedKey(widget.userId)) ?? []).toSet();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _unarchive(Map<String, dynamic> chat) async {
    final key = _chatId(chat);
    final next = <String>{..._archived}..remove(key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_chatArchivedKey(widget.userId), next.toList());
    if (mounted) setState(() => _archived = next);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded)),
          title: Text(_chatText('ارشیف شوي چټونه', 'گفتگوهای بایگانی‌شده', 'Archived chats')),
        ),
        bottomNavigationBar: _chatBottomNavigationBar(context, widget.onSelectTab),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : _chats.where((raw) => _archived.contains(_chatId(_chatMap(raw)))).isEmpty
                  ? Center(
                      child: Text(
                        _chatText('ارشیف شوي چټونه نشته.', 'گفتگوی بایگانی‌شده‌ای نیست.', 'No archived chats.'),
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final raw in _chats.where((item) => _archived.contains(_chatId(_chatMap(item)))))
                          ListTile(
                            leading: _chatAvatar(
                              context,
                              widget.api,
                              _chatStr(_chatMap(raw)['type']) == 'group'
                                  ? <String, dynamic>{'n': _chatMap(raw)['title']}
                                  : _chatMap(_chatMap(raw)['user']),
                              group: _chatStr(_chatMap(raw)['type']) == 'group',
                            ),
                            title: Text(
                              _chatStr(_chatMap(raw)['type']) == 'group'
                                  ? _chatStr(_chatMap(raw)['title'])
                                  : _chatName(_chatMap(_chatMap(raw)['user'])),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(_chatStr(_chatMap(raw)['last']), maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: TextButton(
                              onPressed: () => _unarchive(_chatMap(raw)),
                              child: Text(_chatText('بېرته راوستل', 'بازیابی', 'Unarchive')),
                            ),
                          ),
                      ],
                    ),
        ),
      );
}
