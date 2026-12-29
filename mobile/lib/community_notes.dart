import 'package:flutter/material.dart' hide Text;
import 'app_utils.dart' show Text, tr;
import 'api_client.dart';
import 'skeletons.dart';

class CommunityNotes extends StatelessWidget {
  const CommunityNotes({super.key, required this.api, required this.post, required this.signedIn});
  final RasanayApi api;
  final Map<String, dynamic> post;
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final note = '${post['communityNote'] ?? ''}'.trim();
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (note.isNotEmpty)
          Card(
            color: colors.surfaceContainerHighest.withOpacity(.72),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.groups_2_outlined, size: 18, color: colors.primary),
                  const SizedBox(width: 7),
                  Expanded(child: Text(tr('Readers added context'),
                    style: TextStyle(color: colors.primary, fontWeight: FontWeight.w800, fontSize: 12))),
                ]),
                const SizedBox(height: 6),
                Text(note, style: const TextStyle(height: 1.55)),
              ]),
            ),
          ),
        if (signedIn)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => _NotesSheet(api: api, postId: '${post['id']}'),
              ),
              icon: const Icon(Icons.groups_2_outlined, size: 18),
              label: Text(tr('Community Notes')),
            ),
          ),
      ]),
    );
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
      notes = RasanayApi.list(r['notes']);
      if (route == 'noteCreate') input.clear();
      canWrite = r['canWrite'] == true;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Widget vote(dynamic n, int value, String label) => OutlinedButton(
        onPressed: busy ? null : () => run('noteVote', {'note_id': n['id'], 'helpful': value}),
        child: Text('${n['vote']}' == '$value' ? '$label ✓' : label),
      );

  @override
  Widget build(BuildContext context) {
    final wrote = notes.any((n) => '${n['mine']}' == '1');
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
        child: ListView(shrinkWrap: true, children: [
          Row(children: [
            Icon(Icons.groups_2_outlined, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('Community Notes'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          Text(tr('Community notes help add context to a post. Include links or sources in your note.'),
            style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          if (busy && notes.isEmpty)
            const NawaCompactSkeleton(rows: 2)
          else if (notes.isEmpty)
            Card(color: colors.surfaceContainerHighest,
              child: Padding(padding: const EdgeInsets.all(14),
                child: Text(tr('No notes yet.'), textAlign: TextAlign.center)))
          else
            for (final n in notes)
              Card(
                margin: const EdgeInsets.only(bottom: 9),
                color: colors.surfaceContainerHighest.withOpacity(.65),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${n['text']}', style: const TextStyle(height: 1.55)),
                    if (canWrite && '${n['mine']}' != '1') ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 7, runSpacing: 6, children: [
                        vote(n, 1, tr('Helpful')),
                        vote(n, 0, tr('Not helpful')),
                      ]),
                    ],
                  ],
                )),
              ),
          if (canWrite && !wrote) ...[
            const SizedBox(height: 7),
            TextField(
              controller: input, maxLength: 1000, minLines: 3, maxLines: 5,
              decoration: InputDecoration(
                hintText: tr('Write a Community Note with a source'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 7),
            FilledButton.icon(
              onPressed: busy ? null : () {
                if (input.text.trim().length < 10) {
                  setState(() => error = tr('This note must be at least 10 characters.'));
                  return;
                }
                run('noteCreate', {'post_id': widget.postId, 'text': input.text.trim()});
              },
              icon: const Icon(Icons.send_rounded),
              label: Text(tr('Submit note')),
            ),
          ],
          if (busy) const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error, style: TextStyle(color: colors.error)),
            ),
        ]),
      ),
    );
  }
}
