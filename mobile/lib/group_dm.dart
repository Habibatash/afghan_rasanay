import 'app_utils.dart' show Text, tr, showAppSnackBar, AppLanguage, localizeDigits;

import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'api_client.dart';
import 'dm_e2ee.dart';

class GroupDmPage extends StatefulWidget {
  const GroupDmPage({super.key, required this.api, required this.groupId, required this.title, required this.userId});
  final RasanayApi api;
  final String groupId;
  final String title;
  final String userId;
  @override
  State<GroupDmPage> createState() => _GroupDmPageState();
}

class _GroupDmPageState extends State<GroupDmPage> {
  final composer = TextEditingController();
  Timer? poll;
  List<dynamic> messages = [];
  List<dynamic> members = [];
  Map<String, dynamic> group = {};
  DmE2eeIdentity? identity;
  bool encrypted = false, loading = true, sending = false, busySecurity = false;
  String? error;
  Map<String, dynamic>? reply;

  @override
  void initState() {
    super.initState();
    load();
    poll = Timer.periodic(const Duration(seconds: 7), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) load(silent: true);
    });
  }

  Future<void> load({bool silent = false}) async {
    try {
      final data = await widget.api.groupThread(widget.groupId, limit: 100);
      final nextGroup = RasanayApi.map(data['group']);
      final nextMembers = RasanayApi.list(data['members']);
      var nextMessages = RasanayApi.list(data['messages']);
      final security = await widget.api.groupE2eeStatus(widget.groupId);
      final nextEncrypted = security['enabled'] == true;
      DmE2eeIdentity? nextIdentity = identity;
      final hasEncryptedHistory = nextMessages.any((raw) =>
          RasanayApi.str(RasanayApi.map(raw)['text']).startsWith('E2EEG1:'));
      if ((nextEncrypted || hasEncryptedHistory) && nextIdentity == null) {
        nextIdentity = await DmE2ee.ensureIdentity(widget.api, widget.userId);
      }
      if (nextIdentity != null) {
        final decoded = <Map<String, dynamic>>[];
        for (final raw in nextMessages) {
          final item = Map<String, dynamic>.from(RasanayApi.map(raw));
          final content = RasanayApi.str(item['text']);
          if (content.startsWith('E2EEG1:')) {
            try {
              item['text'] = await DmE2ee.decryptGroup(identity: nextIdentity, envelope: content);
            } catch (_) {
              item['text'] = '🔒 دا کوډ شوی پیغام د دې وسیلې په کیلي نه لوستل کېږي.';
            }
          }
          decoded.add(item);
        }
        nextMessages = decoded;
      }
      if (mounted) setState(() {
        group = nextGroup;
        members = nextMembers;
        messages = nextMessages;
        encrypted = nextEncrypted;
        identity = nextIdentity;
        error = null;
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        if (!silent || messages.isEmpty) error = '$e';
        loading = false;
      });
    }
  }

  void _toast(Object message) {
    if (!mounted) return;
    showAppSnackBar(context, '$message');
  }

  Future<void> toggleEncryption() async {
    if (busySecurity) return;
    setState(() => busySecurity = true);
    try {
      if (encrypted) {
        await widget.api.groupSetE2ee(widget.groupId, false);
        if (mounted) _toast('د ګروپ خوندي پیغامونه بند شول.');
      } else {
        final nextIdentity = await DmE2ee.ensureIdentity(widget.api, widget.userId);
        final status = await widget.api.groupE2eeStatus(widget.groupId);
        final list = RasanayApi.list(status['members']);
        final missing = list.where((v) => RasanayApi.str(RasanayApi.map(v)['public_key']).isEmpty).toList();
        if (missing.isNotEmpty) {
          final names = missing.map((v) {
            final m = RasanayApi.map(v);
            return RasanayApi.str(m['name'], RasanayApi.str(m['handle']));
          }).join('، ');
          final note = AppLanguage.current == 'en'
    ? 'These members need to open the app once to register their secure messaging keys: $names'
    : 'دا غړي باید لومړی اپ پرانیزي څو د خوندي پیغام کیلي یې ثبت شي: $names';
throw ApiException(note);
        }
        await widget.api.groupSetE2ee(widget.groupId, true);
        identity = nextIdentity;
        if (mounted) _toast('د ګروپ خوندي پیغامونه فعال شول.');
      }
      await load();
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => busySecurity = false);
    }
  }

  Future<void> sendMessage() async {
    final value = composer.text.trim();
    if (value.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      if (encrypted) {
        final currentIdentity = identity ?? await DmE2ee.ensureIdentity(widget.api, widget.userId);
        final status = await widget.api.groupE2eeStatus(widget.groupId);
        final payloads = await DmE2ee.encryptForGroup(
          identity: currentIdentity,
          plainText: value,
          members: RasanayApi.list(status['members']),
        );
        await widget.api.groupSend(widget.groupId, 'encrypted',
          replyToId: reply == null ? null : RasanayApi.str(reply!['id']),
          encryptedFor: payloads);
      } else {
        await widget.api.groupSend(widget.groupId, value,
          replyToId: reply == null ? null : RasanayApi.str(reply!['id']));
      }
      composer.clear();
      reply = null;
      await load();
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  String get _myRole {
    for (final raw in members) {
      final member = RasanayApi.map(raw);
      if (RasanayApi.str(member['id']) == widget.userId) {
        return RasanayApi.str(member['role'], 'member');
      }
    }
    return 'member';
  }

  bool get _canManage => _myRole == 'owner' || _myRole == 'admin';

  String _roleLabel(String role) => switch (role) {
        'owner' => tr('مالک'),
        'admin' => tr('مدیر'),
        _ => tr('غړی'),
      };

  Future<void> _addMember() async {
    if (!_canManage) return;
    final controller = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ګروپ ته نوی غړی ورزیاتول'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: tr('د کارن نوم'),
            hintText: '@username',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ورزیاتول')),
        ],
      ),
    );
    final handle = controller.text.trim().replaceFirst(RegExp(r'^@'), '');
    controller.dispose();
    if (accepted != true || handle.isEmpty) return;
    try {
      final profile = await widget.api.profile(handle);
      final user = RasanayApi.map(profile['user']);
      final id = RasanayApi.str(user['id'], RasanayApi.str(user['uid']));
      if (id.isEmpty) throw const ApiException('کارن ونه موندل شو.');
      await widget.api.groupAddMember(widget.groupId, id);
      await load();
      _toast('غړی ګروپ ته ورزیات شو.');
    } catch (e) {
      _toast(e);
    }
  }

  Future<void> _renameGroup() async {
    if (!_canManage) return;
    final controller = TextEditingController(text: RasanayApi.str(group['title'], widget.title));
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('د ګروپ نوم بدلول'),
        content: TextField(controller: controller, maxLength: 80,
          decoration: const InputDecoration(labelText: tr('نوی نوم'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبتول')),
        ],
      ),
    );
    final title = controller.text.trim();
    controller.dispose();
    if (accepted != true || title.isEmpty) return;
    try {
      await widget.api.groupRename(widget.groupId, title);
      await load();
    } catch (e) { _toast(e); }
  }

  Future<void> _leaveGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('له ګروپ څخه وتل'),
        content: const Text('ایا غواړئ له دې ګروپ څخه ووځئ؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('نه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('وتل')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.groupLeave(widget.groupId);
      if (mounted) Navigator.pop(context);
    } catch (e) { _toast(e); }
  }

  Future<void> showMembers() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('د ګروپ غړي')),
          ...members.map((raw) {
            final member = RasanayApi.map(raw);
            final targetId = RasanayApi.str(member['id']);
            final targetRole = RasanayApi.str(member['role']);
            final canRemove = _canManage && targetId != widget.userId &&
                targetRole != 'owner' && (_myRole == 'owner' || targetRole != 'admin');
            final canTransfer = _myRole == 'owner' && targetId != widget.userId && targetRole != 'owner';
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(RasanayApi.str(member['n'])),
              subtitle: Row(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('@${RasanayApi.str(member['h'])}'),
                  ),
                  const SizedBox(width: 4),
                  Text('· ${_roleLabel(targetRole)}'),
                ],
              ),
              trailing: (canRemove || canTransfer) ? PopupMenuButton<String>(
                tooltip: tr('د غړي اداره'),
                onSelected: (action) async {
                  Navigator.pop(ctx);
                  try {
                    if (action == 'transfer') {
                      await widget.api.groupTransferOwnership(widget.groupId, targetId);
                      _toast('د ګروپ مالکیت نوي خاوند ته وسپارل شو. تاسې اوس د مدیر په توګه پاتې یاست.');
                    } else if (action == 'remove') {
                      await widget.api.groupRemoveMember(widget.groupId, targetId);
                    }
                    await load();
                  } catch (e) { if (mounted) _toast(e); }
                },
                itemBuilder: (_) => [
                  if (canTransfer)
                    const PopupMenuItem(value: 'transfer', child: Text('د ګروپ خاوند ټاکل')),
                  if (canRemove)
                    const PopupMenuItem(value: 'remove', child: Text('غړی لرې کول')),
                ],
              ) : null,
            );
          }),
        ]),
      ),
    );
  }

  Future<void> showMessageActions(Map<String, dynamic> message) async {
    const emojis = ['❤️', '😂', '👍', '😮', '😢', '🙏'];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('غبرګون وټاکئ'),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: emojis.map((emoji) => IconButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await widget.api.groupReactMessage(RasanayApi.str(message['id']), emoji);
                    await load(silent: true);
                  } catch (e) { if (mounted) _toast('$e'); }
                },
                icon: Text(emoji, style: const TextStyle(fontSize: 25)),
              )).toList(),
            ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('ځواب ورکول'),
              onTap: () { Navigator.pop(ctx); setState(() => reply = message); },
            ),
            if (message['mine'] == true)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('پیغام حذف کول'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await widget.api.groupDeleteMessage(RasanayApi.str(message['id']));
                    await load(silent: true);
                  } catch (e) { if (mounted) _toast('$e'); }
                },
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(RasanayApi.str(group['title'], widget.title)),
        Builder(builder: (context) {
          final memberCount = RasanayApi.integer(group['member_count']);
          final count = localizeDigits('$memberCount');
          final label = AppLanguage.current == 'en'
              ? (memberCount == 1 ? 'member' : 'members')
              : (memberCount == 1 ? 'غړی' : 'غړي');
          return Text('$count $label', style: Theme.of(context).textTheme.bodySmall);
        }),
      ]),
      actions: [
        if (_canManage)
          IconButton(
            tooltip: tr('نوی غړی ورزیاتول'),
            onPressed: _addMember,
            icon: const Icon(Icons.person_add_alt_1_outlined),
          ),
        PopupMenuButton<String>(
          tooltip: tr('د ګروپ نور انتخابونه'),
          onSelected: (action) {
            if (action == 'rename') _renameGroup();
            if (action == 'leave') _leaveGroup();
          },
          itemBuilder: (_) => [
            if (_canManage)
              const PopupMenuItem(value: 'rename', child: Text('د ګروپ نوم بدلول')),
            const PopupMenuItem(value: 'leave', child: Text('له ګروپ څخه وتل')),
          ],
        ),
        IconButton(
          tooltip: tr(encrypted ? 'خوندي پیغامونه بندول' : 'خوندي پیغامونه فعالول'),
          onPressed: busySecurity ? null : toggleEncryption,
          icon: busySecurity
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(encrypted ? Icons.lock : Icons.lock_open_outlined),
        ),
        IconButton(tooltip: tr('غړي'), onPressed: showMembers, icon: const Icon(Icons.groups_outlined)),
      ],
    ),
    body: loading && messages.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : error != null && messages.isEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(error!, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                FilledButton.tonal(onPressed: () => load(), child: const Text('بیا هڅه')),
              ]))
            : Column(children: [
                if (encrypted)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Text('دا ګروپ په پای تر پای ډول کوډ شوی دی.', style: Theme.of(context).textTheme.bodySmall),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: load,
                    child: ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = RasanayApi.map(messages[messages.length - 1 - index]);
                        final mine = message['mine'] == true;
                        final sender = RasanayApi.map(message['sender']);
                        final reactions = RasanayApi.map(message['reactions']);
                        return Align(
                          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: GestureDetector(
                            onLongPress: () => showMessageActions(message),
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 310),
                              margin: const EdgeInsets.only(bottom: 9),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: mine ? Theme.of(context).colorScheme.primaryContainer
                                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (!mine)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(RasanayApi.str(sender['n']),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  ),
                                if (message['reply_to'] is Map)
                                  Text('${tr('ځواب')}: ${RasanayApi.str(RasanayApi.map(message['reply_to'])['text'])}',
                                    maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall),
                                Text(RasanayApi.str(message['text'])),
                                if (reactions.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Wrap(spacing: 6, children: reactions.entries.map((e) =>
                                      Text('${e.key} ${e.value}', style: Theme.of(context).textTheme.labelSmall)
                                    ).toList()),
                                  ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (reply != null)
                  ListTile(
                    dense: true,
                    title: Text('${tr('ځواب')}: ${RasanayApi.str(reply!['text'])}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(onPressed: () => setState(() => reply = null), icon: const Icon(Icons.close)),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                    child: Row(children: [
                      Expanded(
                        child: TextField(
                          controller: composer,
                          minLines: 1,
                          maxLines: 5,
                          decoration: InputDecoration(hintText: tr('پیغام ولیکئ…'), border: const OutlineInputBorder()),
                          onSubmitted: (_) => sendMessage(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: sending ? null : sendMessage,
                        icon: sending
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send),
                      ),
                    ]),
                  ),
                ),
              ]),
  );

  @override
  void dispose() {
    poll?.cancel();
    composer.dispose();
    super.dispose();
  }
}
