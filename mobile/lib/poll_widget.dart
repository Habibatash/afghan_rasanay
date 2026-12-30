import 'app_utils.dart' show Text, showAppSnackBar, AppLanguage, localizeDigits, nawaVisiblePollCardCount;
import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:visibility_detector/visibility_detector.dart';
import 'api_client.dart';
import 'disk_image_cache.dart';

String _pollUi(String ps, String fa, String en, String ar, String ur) {
  switch (AppLanguage.current) {
    case 'fa': return fa;
    case 'en': return en;
    case 'ar': return ar;
    case 'ur': return ur;
    default: return ps;
  }
}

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
  bool _countedVisible = false;

  void _setPollVisibility(bool visible) {
    if (_countedVisible == visible) return;
    _countedVisible = visible;
    if (visible) {
      nawaVisiblePollCardCount.value++;
    } else if (nawaVisiblePollCardCount.value > 0) {
      nawaVisiblePollCardCount.value--;
    }
  }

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
    if (remaining <= 0) return '';
    final duration = Duration(milliseconds: remaining);
    final left = _pollUi('پاتې', 'باقی', 'left', 'متبقية', 'باقی');
    if (duration.inDays > 0) {
      return '${localizeDigits('${duration.inDays}')} ${_pollUi('ورځې', 'روز', 'days', 'أيام', 'دن')} $left';
    }
    if (duration.inHours > 0) {
      final minutes = duration.inMinutes.remainder(60);
      final hoursLabel = _pollUi('ساعت', 'ساعت', 'hr', 'ساعة', 'گھنٹے');
      final minutesLabel = _pollUi('دقیقې', 'دقیقه', 'min', 'دقيقة', 'منٹ');
      final hours = '${localizeDigits('${duration.inHours}')} $hoursLabel';
      return minutes > 0
          ? '$hours ${localizeDigits('$minutes')} $minutesLabel $left'
          : '$hours $left';
    }
    if (duration.inMinutes > 0) {
      return '${localizeDigits('${duration.inMinutes}')} ${_pollUi('دقیقې', 'دقیقه', 'min', 'دقيقة', 'منٹ')} $left';
    }
    return '${localizeDigits('${duration.inSeconds.clamp(1, 59)}')} ${_pollUi('ثانیې', 'ثانیه', 'sec', 'ثانية', 'سیکنڈ')} $left';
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
    if (_countedVisible && nawaVisiblePollCardCount.value > 0) {
      nawaVisiblePollCardCount.value--;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = RasanayApi.list(poll['options']);
    final total = RasanayApi.integer(poll['total_votes']);
    final voted = _myVoteId != null;
    final closed = poll['closed'] == true || _remainingMs <= 0;
    return VisibilityDetector(
      key: ValueKey('nawa-poll-${widget.postId}'),
      onVisibilityChanged: (info) =>
          _setPollVisibility(info.visibleFraction >= 0.12),
      child: Container(
      margin: const EdgeInsets.only(top: 10, bottom: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_pollUi('نظرپوښتنه', 'نظرسنجی', 'Poll', 'استطلاع', 'رائے شماری'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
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
            final votesLabel = _pollUi(
              votes == 1 ? 'رایه' : 'رایې',
              'رأی',
              votes == 1 ? 'vote' : 'votes',
              'تصويت',
              'ووٹ',
            );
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
                          '${localizeDigits('$percent')}% · ${localizeDigits('$votes')} $votesLabel',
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
            Expanded(child: Text(
              '${localizeDigits('$total')} ${_pollUi('رایې', 'رأی', 'votes', 'تصويت', 'ووٹ')}',
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            )),
            Flexible(child: Text(
              closed
                  ? _pollUi('پای ته رسېدلې', 'پایان یافته', 'Closed', 'انتهى', 'ختم ہو گیا')
                  : voted
                      ? _pollUi('ستاسې رایه ثبت شوه', 'رأی شما ثبت شد', 'Your vote was submitted', 'تم تسجيل تصويتك', 'آپ کا ووٹ درج ہو گیا')
                      : _pollUi('د رایې ورکولو لپاره انتخاب وټاکئ', 'برای رأی دادن یک گزینه انتخاب کنید', 'Choose an option to vote', 'اختر خياراً للتصويت', 'ووٹ دینے کے لیے ایک اختیار منتخب کریں'),
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            )),
          ]),
          if (_remainingLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(_remainingLabel,
                style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
            ),
          ],
          if (busy) const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        ],
      ),
      ),
    );
  }
}
