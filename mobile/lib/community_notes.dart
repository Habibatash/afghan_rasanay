import 'package:flutter/material.dart' hide Text;
import 'app_utils.dart' show Text, tr;
import 'api_client.dart';

class CommunityNotes extends StatelessWidget {
  const CommunityNotes({super.key, required this.api, required this.post, required this.signedIn});
  final RasanayApi api;
  final Map<String, dynamic> post;
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final note = post['communityNote'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null)
        Card(child: Padding(padding: const EdgeInsets.all(10), child: Text('${tr('👥 لوستونکو اضافي معلومات ورزیات کړي')}\n$note'))),
      if (signedIn)
        TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => _NotesSheet(api: api, postId: '${post['id']}'),
          ),
          child: const Text('د ټولنې یادونې'),
        ),
    ]);
  }
}

class _NotesSheet extends StatefulWidget {
  const _NotesSheet({required this.api, required this.postId});
  final RasanayApi api;
  final String postId;
  @override
  State<_NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<_NotesSheet> {
  final input = TextEditingController();
  List<dynamic> notes = [];
  bool canWrite = false, busy = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> run([String? route, Map<String, dynamic>? body]) async {
    if (busy) return;
    setState(() { busy = true; error = ''; });
    try {
      if (route != null) await widget.api.send(route, body);
      final r = await widget.api.get('notes', {'post_id': widget.postId});
      notes = List<dynamic>.from(r['notes'] as List);
      canWrite = r['canWrite'] == true;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Widget vote(dynamic n, int value, String label) => TextButton(
        onPressed: busy ? null : () => run('noteVote', {'note_id': n['id'], 'helpful': value}),
        child: Text('${n['vote']}' == '$value' ? '$label ✓' : label),
      );

  @override
  Widget build(BuildContext context) {
    final wrote = notes.any((n) => '${n['mine']}' == '1');
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, children: [
        if (busy) const LinearProgressIndicator(),
        if (error.isNotEmpty) Text(error),
        for (final n in notes) ...[
          Text('${n['text']}'),
          if (canWrite && '${n['mine']}' != '1')
            Row(children: [vote(n, 1, 'ګټور'), vote(n, 0, 'غیرګټور')]),
          const Divider(),
        ],
        if (canWrite && !wrote) ...[
          TextField(controller: input, maxLength: 1000, maxLines: 3, decoration: const InputDecoration(hintText: 'د ټولنې یادونه ولیکئ')),
          FilledButton(
            onPressed: busy ? null : () => run('noteCreate', {'post_id': widget.postId, 'text': input.text}),
            child: const Text('ولېږئ'),
          ),
        ],
      ]),
    );
  }
}
