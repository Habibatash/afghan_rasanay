import 'app_utils.dart' show Text, tr, showAppSnackBar, AppLanguage, localizeDigits;
import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'api_client.dart';
import 'disk_image_cache.dart';

class PollWidget extends StatefulWidget {
  const PollWidget({
    super.key,
    required this.api,
    required this.postId,
    required this.poll,
    required this.signedIn,
    required this.onLogin,
  });

  final RasanayApi api;
  final String postId;
  final Map<String, dynamic> poll;
  final bool signedIn;
  final Future<void> Function() onLogin;

  @override
  State<PollWidget> createState() => _PollWidgetState();
}

class _PollWidgetState extends State<PollWidget> {
  late Map<String, dynamic> poll;
  bool busy = false;
  Timer? refreshTimer;
  Timer? countdownTimer;
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    poll = Map<String, dynamic>.from(widget.poll);
    refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) => refreshResults());
    countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && poll['ends_at'] != null) setState(() {});
    });
  }

  Future<void> refreshResults() async {
    if (refreshing || busy || !mounted) return;
    refreshing = true;
    try {
      final result = await widget.api.pollResults(widget.postId);
      if (mounted && result['poll'] is Map) {
        setState(() => poll = Map<String, dynamic>.from(RasanayApi.map(result['poll'])));
      }
    } catch (_) {
      // Keep the last known results when the connection is unavailable.
    } finally {
      refreshing = false;
    }
  }

  int get _remainingMs {
    final endsAt = RasanayApi.integer(poll['ends_at']);
    if (endsAt > 0) {
      return (endsAt - DateTime.now().millisecondsSinceEpoch).clamp(0, 1 << 62);
    }
    return RasanayApi.integer(poll['remaining_ms']).clamp(0, 1 << 62);
  }

  String get _remainingLabel {
    final remaining = _remainingMs;
    if (remaining <= 0) return tr('پای ته رسېدلې');
    final duration = Duration(milliseconds: remaining);
    if (duration.inDays > 0) {
      return '${localizeDigits('${duration.inDays}')} ${tr('ورځې پاتې')}';
    }
    if (duration.inHours > 0) {
      final minutes = duration.inMinutes.remainder(60);
      return '${localizeDigits('${duration.inHours}')} ${tr('ساعت')} ${localizeDigits('$minutes')} ${tr('دقیقې پاتې')}';
    }
    if (duration.inMinutes > 0) {
      return '${localizeDigits('${duration.inMinutes}')} ${tr('دقیقې پاتې')}';
    }
    return '${localizeDigits('${duration.inSeconds.clamp(1, 59)}')} ${tr('ثانیې پاتې')}';
  }

  String? get _myVoteId {
    final value = poll['my_vote'] ?? poll['voted_option_id'];
    final id = RasanayApi.str(value);
    return id.isEmpty ? null : id;
  }

  @override
  void didUpdateWidget(covariant PollWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.poll != widget.poll) {
      poll = Map<String, dynamic>.from(widget.poll);
      if (mounted) setState(() {});
    }
  }

  Future<void> vote(String optionId) async {
    if (!widget.signedIn) {
      await widget.onLogin();
      return;
    }
    if (busy || poll['closed'] == true || _remainingMs <= 0 || _myVoteId != null) return;
    final before = Map<String, dynamic>.from(poll);
    final optimistic = Map<String, dynamic>.from(poll);
    final options = RasanayApi.list(optimistic['options'])
        .map((value) => Map<String, dynamic>.from(RasanayApi.map(value)))
        .toList();
    final selected = options.indexWhere(
      (value) => RasanayApi.str(value['id']) == optionId,
    );
    if (selected < 0) return;
    final total = RasanayApi.integer(optimistic['total_votes']) + 1;
    options[selected]['votes'] = RasanayApi.integer(options[selected]['votes']) + 1;
    for (final option in options) {
      option['percent'] = total > 0
          ? (100 * RasanayApi.integer(option['votes']) / total).round()
          : 0;
    }
    optimistic['options'] = options;
    optimistic['total_votes'] = total;
    optimistic['voted_option_id'] = optionId;
    optimistic['my_vote'] = optionId;
    setState(() {
      busy = true;
      poll = optimistic;
    });
    try {
      final result = await widget.api.votePoll(widget.postId, optionId);
      if (mounted) setState(() {
        poll = Map<String, dynamic>.from(RasanayApi.map(result['poll']));
        busy = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() { busy = false; poll = before; });
        showAppSnackBar(context, '$error');
      }
    }
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = RasanayApi.list(poll['options']);
    final total = RasanayApi.integer(poll['total_votes']);
    final voted = _myVoteId != null;
    final closed = poll['closed'] == true || _remainingMs <= 0;
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('نظرپوښتنه',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 9),
          if (RasanayApi.str(poll['image']).isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: DiskCachedImage(
                widget.api.imageUrl(RasanayApi.str(poll['image']), maxWidth: 1080),
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 9),
          ],
          ...options.map((raw) {
            final option = RasanayApi.map(raw);
            final id = RasanayApi.str(option['id']);
            final votes = RasanayApi.integer(option['votes']);
            final percent = RasanayApi.integer(option['percent']).clamp(0, 100);
            final selected = _myVoteId == id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: busy || voted || closed ? null : () => vote(id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    border: Border.all(color: selected
                      ? const Color(0xFF1D9BF0)
                      : Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: Text(RasanayApi.str(option['text']),
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text(
                          AppLanguage.current == 'en'
                              ? '${localizeDigits('$percent')}% · ${localizeDigits('$votes')} ${votes == 1 ? 'vote' : 'votes'}'
                              : '${localizeDigits('$percent')}٪ · ${localizeDigits('$votes')} ${votes == 1 ? 'رایه' : 'رایې'}',
                        ),
                      ]),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          minHeight: 7,
                          value: percent / 100,
                          backgroundColor: Theme.of(context).dividerColor,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            selected ? const Color(0xFF1D9BF0)
                              : Theme.of(context).colorScheme.primary.withOpacity(.55),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          Row(children: [
            Expanded(child: Text('$total ${tr('رایې')}',
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor))),
            Text(tr(closed ? 'پای ته رسېدلې' : (voted ? 'ستاسې رایه ثبت شوه' : 'د رایې ورکولو لپاره انتخاب وټاکئ')),
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(_remainingLabel,
              style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
          ),
          if (busy) const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        ],
      ),
    );
  }
}
