import 'app_utils.dart' show Text, tr, showAppSnackBar;
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'permissions_service.dart';
import 'api_client.dart';

bool _callOpen = false;

void _say(BuildContext context, Object message) {
  if (context.mounted) showAppSnackBar(context, '$message');
}

Future<void> _open(BuildContext context, RasanayApi api, dynamic id, String kind, String name, bool incoming) async {
  if (_callOpen) return;
  _callOpen = true;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CallPage(api: api, id: id, video: kind == 'video', name: name, incoming: incoming)));
  _callOpen = false;
}

Future<void> checkIncomingCall(BuildContext context, RasanayApi api) async {
  if (_callOpen) return;
  try {
    final dynamic r = await api.send('dmCall', {'op': 'incoming'});
    final dynamic c = r['call'];
    if (c != null && context.mounted) await _open(context, api, c['id'], '${c['kind']}', '${c['name']}', true);
  } catch (_) {}
}

List<Widget> callActions(BuildContext context, RasanayApi api, Map<String, dynamic> user) => [
  for (final kind in ['audio', 'video'])
    IconButton(
      tooltip: tr(kind == 'audio' ? 'غږیز زنګ' : 'تصویري زنګ'),
      icon: Icon(kind == 'audio' ? Icons.call_outlined : Icons.videocam_outlined),
      onPressed: () async {
        try {
          final dynamic r = await api.send('dmCall', {'op': 'start', 'uid': user['id'], 'kind': kind});
          if (context.mounted) await _open(context, api, r['id'], kind, '${user['n']}', false);
        } catch (e) {
          if (context.mounted) _say(context, e);
        }
      },
    ),
];

class CallPage extends StatefulWidget {
  const CallPage({super.key, required this.api, required this.id, required this.video, required this.name, required this.incoming});
  final RasanayApi api;
  final dynamic id;
  final bool video, incoming;
  final String name;
  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  Room? room;
  Timer? timer;
  late bool ringing = widget.incoming;
  bool mic = true, speaker = false, front = true, closed = false;

  @override
  void initState() {
    super.initState();
    speaker = widget.video;
    timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        final dynamic r = await widget.api.send('dmCall', {'op': 'status', 'id': widget.id});
        if (r['status'] == 'ended') _close();
        if (r['status'] == 'accepted' && !widget.incoming) await _join(r);
      } catch (_) {}
    });
  }

  void _close() {
    if (closed || !mounted) return;
    closed = true;
    Navigator.of(context).pop();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _join(dynamic r) async {
    if (room != null || !mounted) return;
    final next = room = Room();
    try {
      if (r['token'] == null) throw '${r['livekit_message']}';
      if (!await AppPermissionService.request(context, Permission.microphone)) {
        await next.disconnect();
        if (identical(room, next)) room = null;
        return;
      }
      if (widget.video &&
          !await AppPermissionService.request(context, Permission.camera)) {
        await next.disconnect();
        if (identical(room, next)) room = null;
        return;
      }
      next.addListener(_refresh);
      await next.connect('${r['livekit_url']}', '${r['token']}');
      await next.localParticipant?.setMicrophoneEnabled(true);
      if (widget.video) await next.localParticipant?.setCameraEnabled(true);
      await Hardware.instance.setSpeakerphoneOn(speaker);
      _refresh();
    } catch (e) {
      if (mounted) _say(context, e);
      _close();
    }
  }

  Future<void> _accept() async {
    setState(() => ringing = false);
    try {
      await _join(await widget.api.send('dmCall', {'op': 'accept', 'id': widget.id}));
    } catch (e) {
      if (mounted) _say(context, e);
      _close();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    room?.removeListener(_refresh);
    room?.disconnect();
    unawaited(widget.api.send('dmCall', {'op': 'end', 'id': widget.id}).then((_) {}, onError: (_) {}));
    super.dispose();
  }

  Widget _button(IconData icon, String label, VoidCallback onTap, [Color color = const Color(0xFF2F3336)]) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.filled(style: IconButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: onTap, icon: Icon(icon)),
      Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    VideoTrack? remote;
    for (final p in room?.remoteParticipants.values ?? <RemoteParticipant>[]) {
      for (final pub in p.videoTrackPublications) {
        remote = pub.track ?? remote;
      }
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: Column(children: [
        const SizedBox(height: 32),
        Text(widget.name, style: const TextStyle(color: Colors.white, fontSize: 24)),
        Text(ringing ? 'زنګ درته راځي' : (room?.remoteParticipants.isNotEmpty ?? false) ? 'زنګ روان دی' : 'نښلېږي…', style: const TextStyle(color: Color(0xFF71767B))),
        Expanded(child: remote == null ? const SizedBox() : VideoTrackRenderer(remote)),
        Wrap(spacing: 18, alignment: WrapAlignment.center, children: ringing
            ? [_button(Icons.call, 'منل', _accept, const Color(0xFF00BA7C)), _button(Icons.call_end, 'ردول', _close, const Color(0xFFF4212E))]
            : [
                _button(mic ? Icons.mic_none : Icons.mic_off_outlined, 'غږ', () async {
                  await room?.localParticipant?.setMicrophoneEnabled(!mic);
                  setState(() => mic = !mic);
                }),
                _button(speaker ? Icons.volume_up_outlined : Icons.hearing, 'سپیکر', () async {
                  await Hardware.instance.setSpeakerphoneOn(!speaker);
                  setState(() => speaker = !speaker);
                }),
                if (widget.video)
                  _button(Icons.cameraswitch_outlined, 'کمره بدلول', () async {
                    for (final pub in room?.localParticipant?.videoTrackPublications ?? []) {
                      final track = pub.track;
                      if (track is LocalVideoTrack) {
                        await track.setCameraPosition(front ? CameraPosition.back : CameraPosition.front);
                        front = !front;
                      }
                    }
                  }),
                _button(Icons.call_end, 'پرې کول', _close, const Color(0xFFF4212E)),
              ]),
        const SizedBox(height: 24),
      ])),
    );
  }
}
