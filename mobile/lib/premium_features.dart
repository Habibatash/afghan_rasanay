import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:url_launcher/url_launcher.dart';
import 'api_client.dart';
import 'gallery_media_saver.dart';
import 'app_utils.dart' show Text, tr, showAppSnackBar;

class PremiumFeaturesPage extends StatefulWidget {
  const PremiumFeaturesPage({super.key, required this.api, required this.currentUser});
  final RasanayApi api;
  final Map<String, dynamic> currentUser;

  @override
  State<PremiumFeaturesPage> createState() => _PremiumFeaturesPageState();
}

class _PremiumFeaturesPageState extends State<PremiumFeaturesPage>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final picker = ImagePicker();
  final articleQuery = TextEditingController();
  final radarQuery = TextEditingController();
  final radarFrom = TextEditingController();
  final radarLikes = TextEditingController();
  final radarReposts = TextEditingController();
  final radarReplies = TextEditingController();
  DateTime? radarSince, radarUntil;
  final giftHandle = TextEditingController();
  final supportSubject = TextEditingController();
  final supportDetails = TextEditingController();
  final reportHandle = TextEditingController();
  final reportUrl = TextEditingController();
  final reportEvidence = TextEditingController();
  final reportDetails = TextEditingController();

  List<dynamic> articles = [], mediaItems = [], gifts = [], tickets = [], reports = [];
  List<dynamic> radarItems = [];
  Map<String, dynamic> adminQueue = {};
  String articleSearch = '', mediaType = 'all', radarTier = 'all',
      radarMedia = 'all', radarSort = 'latest', giftTier = 'gold', giftPeriod = 'month',
      supportCategory = 'account';
  bool loadingArticles = false, loadingMedia = false, loadingRadar = false,
      loadingAccount = false, busy = false, showAdminQueue = false;
  String? errorArticles, errorMedia, errorRadar, errorAccount;
  String? giftReceipt;

  bool get isAdmin => widget.currentUser['role']?.toString() == 'admin';
  bool get isPremiumPlus => const {'blue','gold','gray'}.contains(RasanayApi.str(widget.currentUser['verified_tier']).toLowerCase()) && RasanayApi.str(widget.currentUser['verification_review_status']).toLowerCase() != 'pending_re_review';
  String s(String key) => tr(key);
  void toast(Object value) {
    if (mounted) showAppSnackBar(context, '$value');
  }

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: isAdmin ? 6 : 5, vsync: this);
    loadArticles();
    loadAccountTools();
    if (isAdmin) loadAdminQueue();
  }

  @override
  void dispose() {
    tabs.dispose();
    articleQuery.dispose(); radarQuery.dispose(); radarFrom.dispose();
    radarLikes.dispose(); radarReposts.dispose(); radarReplies.dispose();
    giftHandle.dispose(); supportSubject.dispose(); supportDetails.dispose();
    reportHandle.dispose(); reportUrl.dispose(); reportEvidence.dispose();
    reportDetails.dispose();
    super.dispose();
  }

  Future<void> loadAdminQueue() async {
    try { final next = await widget.api.premiumParityAdminQueue(); if (mounted) setState(() => adminQueue = next); }
    catch (e) { if (mounted) toast(e); }
  }

  Future<void> loadArticles() async {
    setState(() { loadingArticles = true; errorArticles = null; });
    try {
      final data = await widget.api.premiumArticleList(query: articleSearch);
      if (mounted) setState(() { articles = RasanayApi.list(data['items']); loadingArticles = false; });
    } catch (e) {
      if (mounted) setState(() { loadingArticles = false; errorArticles = '$e'; });
    }
  }

  Future<void> loadMedia() async {
    setState(() { loadingMedia = true; errorMedia = null; });
    try {
      final data = await widget.api.mediaStudio(type: mediaType);
      if (mounted) setState(() { mediaItems = RasanayApi.list(data['items']); loadingMedia = false; });
    } catch (e) {
      if (mounted) setState(() { loadingMedia = false; errorMedia = '$e'; });
    }
  }

  Future<void> runRadar() async {
    setState(() { loadingRadar = true; errorRadar = null; });
    try {
      final data = await widget.api.radarSearch(
        query: radarQuery.text.trim(), from: radarFrom.text.trim(),
        minLikes: int.tryParse(radarLikes.text) ?? 0,
        minReposts: int.tryParse(radarReposts.text) ?? 0,
        minReplies: int.tryParse(radarReplies.text) ?? 0,
        tier: radarTier, media: radarMedia, sort: radarSort,
        since: radarSince?.millisecondsSinceEpoch ?? 0,
        until: radarUntil == null ? 0 : radarUntil!.add(const Duration(days:1)).subtract(const Duration(milliseconds:1)).millisecondsSinceEpoch,
      );
      if (mounted) setState(() { radarItems = RasanayApi.list(data['items']); loadingRadar = false; });
    } catch (e) {
      if (mounted) setState(() { loadingRadar = false; errorRadar = '$e'; });
    }
  }

  Future<void> loadAccountTools() async {
    setState(() { loadingAccount = true; errorAccount = null; });
    try {
      final values = await Future.wait([
        widget.api.premiumGiftList(),
        widget.api.premiumSupportList(),
        widget.api.impersonationReportList(),
      ]);
      if (mounted) setState(() {
        gifts = values[0]; tickets = values[1]; reports = values[2];
        loadingAccount = false;
      });
    } catch (e) {
      if (mounted) setState(() { loadingAccount = false; errorAccount = '$e'; });
    }
  }

  Future<String> _receiptDataUri() async {
    final file = await picker.pickImage(
      source: ImageSource.gallery, imageQuality: 88, maxWidth: 1440, maxHeight: 1440,
    );
    if (file == null) return '';
    final bytes = await file.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw const ApiException('د رسید انځور د لوستلو وړ نه دی.');
    var photo = decoded;
    var quality = 80;
    var output = img.encodeJpg(photo, quality: quality);
    while (output.length > 520000 && quality > 40) {
      quality -= 8;
      output = img.encodeJpg(photo, quality: quality);
    }
    while (output.length > 520000 && photo.width > 540 && photo.height > 540) {
      photo = img.copyResize(photo, width: (photo.width * .8).round(),
        height: (photo.height * .8).round(), interpolation: img.Interpolation.average);
      output = img.encodeJpg(photo, quality: 48);
    }
    if (output.length > 620000) throw const ApiException('رسید ډېر لوی دی؛ کوچنی انځور وټاکئ.');
    return 'data:image/jpeg;base64,${base64Encode(output)}';
  }

  Future<void> createGift() async {
    if (giftHandle.text.trim().isEmpty || giftReceipt == null || busy) {
      toast('د اخیستونکي کارن نوم او د بانکي رسید انځور اړین دي.'); return;
    }
    setState(() => busy = true);
    try {
      final result = await widget.api.premiumGiftRequest(
        recipientHandle: giftHandle.text.trim(), tier: giftTier,
        period: giftPeriod, receiptDataUri: giftReceipt!,
      );
      giftHandle.clear(); giftReceipt = null;
      await loadAccountTools();
      toast('د ډالۍ تادیه د ادارې د تایید لپاره ولېږل شوه · ${result['amount_afn']} AFN');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> createSupport() async {
    if (supportSubject.text.trim().length < 3 || supportDetails.text.trim().length < 10 || busy) {
      toast('د ملاتړ سرلیک او بشپړ وضاحت ولیکئ.'); return;
    }
    setState(() => busy = true);
    try {
      await widget.api.premiumSupportCreate(
        category: supportCategory, subject: supportSubject.text.trim(),
        details: supportDetails.text.trim(),
      );
      supportSubject.clear(); supportDetails.clear();
      await loadAccountTools();
      toast('د ملاتړ غوښتنه ثبت شوه.');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> createImpersonationReport() async {
    if (reportHandle.text.trim().isEmpty || reportDetails.text.trim().length < 10 || busy) {
      toast('د راپور شوي حساب نوم او لږ تر لږه ۱۰ توري وضاحت ولیکئ.'); return;
    }
    setState(() => busy = true);
    try {
      await widget.api.impersonationReportCreate(
        targetHandle: reportHandle.text.trim(),
        targetUrl: reportUrl.text.trim(), evidenceUrl: reportEvidence.text.trim(),
        details: reportDetails.text.trim(),
      );
      reportHandle.clear(); reportUrl.clear(); reportEvidence.clear(); reportDetails.clear();
      await loadAccountTools();
      toast('د جعلي حساب راپور د ادارې کتنې ته ولېږل شو.');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _pickRadarDate({required bool start}) async {
    final now = DateTime.now();
    final current = start ? radarSince : radarUntil;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days:1)),
      helpText: start ? s('له نېټې') : s('تر نېټې'),
    );
    if (picked != null && mounted) {
      setState(() {
        if (start) { radarSince = picked; }
        else { radarUntil = picked; }
      });
    }
  }

  void _wrapArticleText(TextEditingController controller, String marker) {
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : start;
    final selected = controller.text.substring(start, end);
    final replacement = '$marker$selected$marker';
    controller.value = controller.value.copyWith(
      text: controller.text.replaceRange(start, end, replacement),
      selection: TextSelection(
        baseOffset: start + marker.length,
        extentOffset: start + marker.length + selected.length,
      ),
      composing: TextRange.empty,
    );
  }

  Future<void> _openMedia(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || !const {'http','https'}.contains(uri.scheme.toLowerCase())) {
      toast('د رسنۍ لینک ناسم دی.'); return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) toast('رسنۍ پرانیستل نه شوه.');
    } catch (e) { toast(e); }
  }

  Future<void> _downloadMedia(String url, {required bool video}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final file = await widget.api.downloadMediaToCache(url, video: video);
      final name = file.uri.pathSegments.last;
      final mime = video
          ? (name.toLowerCase().endsWith('.webm') ? 'video/webm' : 'video/mp4')
          : (name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
      final saved = await GalleryMediaSaver.saveFile(file, displayName: name, mimeType: mime);
      toast('رسنۍ ګالري ته خوندي شوه: $saved');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> createArticle({String? id, String title = '', String excerpt = '', String body = '', String coverUrl = ''}) async {
    final titleController = TextEditingController(text: title);
    final excerptController = TextEditingController(text: excerpt);
    final bodyController = TextEditingController(text: body);
    final coverController = TextEditingController(text: coverUrl);
    String status = 'published';
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) =>
      StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: Text(id == null ? s('نوې مقاله') : s('مقاله سمول')),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titleController, maxLength: 180,
              decoration: InputDecoration(labelText: s('د مقالې سرلیک'))),
            TextField(controller: excerptController, maxLength: 500, maxLines: 2,
              decoration: InputDecoration(labelText: s('لنډیز'))),
            TextField(controller: coverController, keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: s('د پوښ انځور HTTPS لینک (اختیاري)'))),
            Wrap(spacing:6, children: [
              OutlinedButton.icon(onPressed: () => _wrapArticleText(bodyController, '**'), icon: const Icon(Icons.format_bold), label: const Text('Bold')),
              OutlinedButton.icon(onPressed: () => _wrapArticleText(bodyController, '_'), icon: const Icon(Icons.format_italic), label: const Text('Italic')),
              OutlinedButton.icon(onPressed: () => _wrapArticleText(bodyController, '## '), icon: const Icon(Icons.title), label: const Text('Heading')),
            ]),
            TextField(controller: bodyController, minLines: 8, maxLines: 16,
              maxLength: 50000, decoration: InputDecoration(labelText: s('د مقالې بشپړ متن'))),
            DropdownButtonFormField<String>(
              value: status, decoration: InputDecoration(labelText: s('د خپرېدو حالت')),
              items: [DropdownMenuItem(value:'draft',child:Text(s('مسوده'))),
                DropdownMenuItem(value:'published',child:Text(s('خپرول')))],
              onChanged: (v) { if (v != null) setDialogState(() => status = v); },
            ),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(s('لغوه'))),
          FilledButton(onPressed: () async {
            try {
              await widget.api.premiumArticleSave(
                id: id, title: titleController.text.trim(), excerpt: excerptController.text.trim(),
                body: bodyController.text.trim(), status: status,
                coverUrl: coverController.text.trim(),
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } catch (e) { toast(e); }
          }, child: Text(s('ثبتول'))),
        ],
      )),
    );
    titleController.dispose(); excerptController.dispose(); bodyController.dispose(); coverController.dispose();
    if (saved == true) { await loadArticles(); toast('مقاله خوندي شوه.'); }
  }

  List<InlineSpan> _articleInlineSpans(String value) {
    final spans=<InlineSpan>[];
    final pattern=RegExp(r'(\\*\\*[^*\\n]+\\*\\*|_[^_\\n]+_)');
    var cursor=0;
    for(final match in pattern.allMatches(value)){
      if(match.start>cursor)spans.add(TextSpan(text:value.substring(cursor,match.start)));
      final token=match.group(0)!;
      if(token.startsWith('**'))spans.add(TextSpan(text:token.substring(2,token.length-2),style:const TextStyle(fontWeight:FontWeight.w900)));
      else spans.add(TextSpan(text:token.substring(1,token.length-1),style:const TextStyle(fontStyle:FontStyle.italic)));
      cursor=match.end;
    }
    if(cursor<value.length)spans.add(TextSpan(text:value.substring(cursor)));
    return spans;
  }

  Widget _articleBody(String value) {
    final blocks=value.replaceAll('\\r','').split(RegExp(r'\\n{2,}'));
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:blocks.map((block){
      final lines=block.split('\\n'),first=block.split('\\n').first;
      if(first.startsWith('# '))return Padding(padding:const EdgeInsets.only(top:14,bottom:6),child:SelectableText.rich(TextSpan(style:const TextStyle(fontSize:21,fontWeight:FontWeight.w900,height:1.4),children:_articleInlineSpans(first.substring(2)))));
      if(first.startsWith('## '))return Padding(padding:const EdgeInsets.only(top:12,bottom:5),child:SelectableText.rich(TextSpan(style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,height:1.4),children:_articleInlineSpans(first.substring(3)))));
      if(lines.every((line)=>line.trimLeft().startsWith('- ')||line.trimLeft().startsWith('* ')))return Padding(padding:const EdgeInsets.only(bottom:10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:lines.map((line)=>Padding(padding:const EdgeInsetsDirectional.only(start:10,bottom:4),child:SelectableText.rich(TextSpan(style:const TextStyle(height:1.65),children:[const TextSpan(text:'•  '),..._articleInlineSpans(line.trimLeft().substring(2))])))).toList()));
      return Padding(padding:const EdgeInsets.only(bottom:12),child:SelectableText.rich(TextSpan(style:const TextStyle(fontSize:15,height:1.75),children:lines.asMap().entries.expand((entry)=>[..._articleInlineSpans(entry.value),if(entry.key<lines.length-1)const TextSpan(text:'\\n')]).toList())));
    }).toList());
  }

  Widget _field(TextEditingController c, String label, {int lines = 1, TextInputType? keyboard}) =>
    TextField(controller: c, minLines: lines, maxLines: lines > 1 ? lines : 1,
      keyboardType: keyboard, decoration: InputDecoration(labelText: s(label), border: const OutlineInputBorder()));

  Widget _error(String? value, VoidCallback retry) {
    if (value == null) return const SizedBox.shrink();
    return Card(child: ListTile(
      leading: const Icon(Icons.error_outline, color: Colors.red),
      title: Text(value, maxLines: 3, overflow: TextOverflow.ellipsis),
      trailing: IconButton(onPressed: retry, icon: const Icon(Icons.refresh)),
    ));
  }

  Widget _articleTab() => RefreshIndicator(onRefresh: loadArticles, child: ListView(
    padding: const EdgeInsets.all(14), children: [
      Text(s('د مقالو د خپرولو مرکز'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 8),
      _field(articleQuery, 'د مقالو لټون'),
      Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(
        onPressed: () { articleSearch = articleQuery.text.trim(); loadArticles(); },
        icon: const Icon(Icons.search), label: Text(s('لټون')))),
      if (isPremiumPlus)
        Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton.icon(
          onPressed: () => createArticle(), icon: const Icon(Icons.edit_note), label: Text(s('نوې مقاله ولیکئ'))))
      else
        Card(child: ListTile(leading: const Icon(Icons.lock_outline),
          title: Text(s('د مقالو خپرول د Gold/Gray پلانونو لپاره دي')),
          subtitle: Text(s('خپرې شوې مقالې د ټولو لپاره د لوستلو وړ دي.')))),
      _error(errorArticles, loadArticles),
      if (loadingArticles) const LinearProgressIndicator(),
      if (!loadingArticles && articles.isEmpty) Center(child: Padding(
        padding: const EdgeInsets.all(24), child: Text(s('تر اوسه مقاله نشته.')))),
      ...articles.map((raw) {
        final a = RasanayApi.map(raw);
        final own = a['own'] == true;
        return Card(child: ListTile(
          title: Text(RasanayApi.str(a['title']), maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text('${RasanayApi.str(a['author'] is Map ? RasanayApi.map(a['author'])['n'] : '')} · ${RasanayApi.str(a['status'])} · ${RasanayApi.str(a['views'])} views',
            maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () async {
            try {
              final detail = await widget.api.premiumArticleGet(RasanayApi.str(a['id']));
              if (!mounted) return;
              showDialog(context: context, builder: (ctx) => AlertDialog(
                title: Text(RasanayApi.str(detail['title'])),
                content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (RasanayApi.str(detail['cover_url']).startsWith('https://'))
                      ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(RasanayApi.str(detail['cover_url']), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                    const SizedBox(height: 10),
                    _articleBody(RasanayApi.str(detail['body'])),
                  ]))),
                actions: [
                  if (own && isPremiumPlus) TextButton(onPressed: () {
                    Navigator.pop(ctx);
                    createArticle(id: RasanayApi.str(detail['id']),
                      title: RasanayApi.str(detail['title']), excerpt: RasanayApi.str(detail['excerpt']),
                      body: RasanayApi.str(detail['body']), coverUrl: RasanayApi.str(detail['cover_url']));
                  }, child: Text(s('سمول'))),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s('بندول'))),
                ],
              ));
            } catch (e) { toast(e); }
          },
        ));
      }),
    ]));

  Widget _radarTab() {
    if (!isPremiumPlus) return Center(child: Card(child: ListTile(
      leading: const Icon(Icons.lock_outline),
      title: Text(s('Radar Search د Gold/Gray پلانونو لپاره دی')),
      subtitle: Text(s('د پرمختللي لټون لپاره فعاله تایید شوې نښه اړینه ده.')),
    )));
    return RefreshIndicator(onRefresh: runRadar, child: ListView(
    padding: const EdgeInsets.all(14), children: [
      Text(s('Radar Search · پرمختللی لټون'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 8),
      _field(radarQuery, 'کلمه یا جمله'),
      const SizedBox(height: 8), _field(radarFrom, 'د لیکوال @کارن نوم'),
      const SizedBox(height: 8), Row(children: [
        Expanded(child: _field(radarLikes, 'لږ تر لږه Likes', keyboard: TextInputType.number)),
        const SizedBox(width: 6), Expanded(child: _field(radarReposts, 'لږ تر لږه Reposts', keyboard: TextInputType.number)),
      ]),
      const SizedBox(height: 8), _field(radarReplies, 'لږ تر لږه Replies', keyboard: TextInputType.number),
      const SizedBox(height: 8), Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => _pickRadarDate(start:true), icon: const Icon(Icons.calendar_today), label: Text(radarSince == null ? s('له نېټې') : '${radarSince!.year}-${radarSince!.month.toString().padLeft(2,'0')}-${radarSince!.day.toString().padLeft(2,'0')}'))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton.icon(onPressed: () => _pickRadarDate(start:false), icon: const Icon(Icons.event), label: Text(radarUntil == null ? s('تر نېټې') : '${radarUntil!.year}-${radarUntil!.month.toString().padLeft(2,'0')}-${radarUntil!.day.toString().padLeft(2,'0')}'))),
      ]),
      const SizedBox(height: 8), DropdownButtonFormField<String>(
        value: radarTier, decoration: InputDecoration(labelText: s('د تایید کچه')),
        items: ['all','blue','gold','gray','none'].map((v) => DropdownMenuItem(value:v,child:Text(v))).toList(),
        onChanged: (v) { if (v != null) setState(() => radarTier = v); },
      ),
      const SizedBox(height: 8), Row(children: [
        Expanded(child: DropdownButtonFormField<String>(
          value: radarMedia, decoration: InputDecoration(labelText: s('د رسنیو ډول')),
          items: ['all','image','video','text'].map((v) => DropdownMenuItem(value:v,child:Text(v))).toList(),
          onChanged: (v) { if (v != null) setState(() => radarMedia = v); })),
        const SizedBox(width: 8),
        Expanded(child: DropdownButtonFormField<String>(
          value: radarSort, decoration: InputDecoration(labelText: s('ترتیب')),
          items: [DropdownMenuItem(value:'latest',child:Text(s('نوي'))),
            DropdownMenuItem(value:'popular',child:Text(s('مشهور')))],
          onChanged: (v) { if (v != null) setState(() => radarSort = v); })),
      ]),
      const SizedBox(height: 10), FilledButton.icon(
        onPressed: loadingRadar ? null : runRadar, icon: const Icon(Icons.radar), label: Text(s('لټون پیل کړئ'))),
      _error(errorRadar, runRadar),
      if (loadingRadar) const LinearProgressIndicator(),
      ...radarItems.map((raw) {
        final p = RasanayApi.map(raw);
        return Card(child: ListTile(
          title: Text(RasanayApi.str(RasanayApi.map(p['user'])['n'])),
          subtitle: Text(RasanayApi.str(p['text']) + '\n♥ ${p['likes'] ?? 0} · ↻ ${p['rts'] ?? 0} · ${p['cm'] ?? 0}',
            maxLines: 5, overflow: TextOverflow.ellipsis),
        ));
      }),
    ]));
  }

  Widget _mediaTab() => RefreshIndicator(onRefresh: loadMedia, child: ListView(
    padding: const EdgeInsets.all(14), children: [
      Text(s('د رسنیو سټوډیو'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: mediaType, decoration: InputDecoration(labelText: s('د رسنیو ډول')),
        items: [DropdownMenuItem(value:'all',child:Text(s('ټول'))),
          DropdownMenuItem(value:'image',child:Text(s('انځورونه'))),
          DropdownMenuItem(value:'video',child:Text(s('ویډیوګانې')))],
        onChanged: (v) { if (v != null) { setState(() => mediaType = v); loadMedia(); } },
      ),
      _error(errorMedia, loadMedia),
      if (loadingMedia) const LinearProgressIndicator(),
      if (!loadingMedia && mediaItems.isEmpty) Center(child: Padding(
        padding: const EdgeInsets.all(24), child: Text(s('رسنۍ ونه موندل شوې.')))),
      ...mediaItems.map((raw) {
        final p = RasanayApi.map(raw);
        final image = RasanayApi.str(p['img']);
        final video = RasanayApi.str(p['video']);
        final url = video.isNotEmpty ? video : image;
        return Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (image.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(12),
              child: Image.network(image, height: 150, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(height:70, child: Icon(Icons.broken_image_outlined)))),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(video.isNotEmpty ? Icons.video_library_outlined : Icons.image_outlined),
              title: Text(RasanayApi.str(p['text']).isEmpty ? s('بې سرلیک رسنۍ') : RasanayApi.str(p['text']),
                maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr),
            ),
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
              OutlinedButton.icon(onPressed: url.isEmpty ? null : () => _openMedia(url),
                icon: const Icon(Icons.open_in_new), label: Text(s('پرانیستل'))),
              FilledButton.tonalIcon(onPressed: url.isEmpty || busy ? null : () => _downloadMedia(url, video: video.isNotEmpty),
                icon: const Icon(Icons.download), label: Text(s('ګالري ته خوندي کول'))),
            ]),
          ],
        )));

      }),
    ]));

  Widget _accountTab() => RefreshIndicator(onRefresh: loadAccountTools, child: ListView(
    padding: const EdgeInsets.all(14), children: [
      Text(s('ځانګړی ملاتړ'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      DropdownButtonFormField<String>(
        value: supportCategory, decoration: InputDecoration(labelText: s('کټګوري')),
        items: ['account','billing','verification','security','technical','organization']
          .map((v) => DropdownMenuItem(value:v,child:Text(v))).toList(),
        onChanged: (v) { if (v != null) setState(() => supportCategory = v); },
      ),
      const SizedBox(height: 8), _field(supportSubject, 'د ملاتړ سرلیک'),
      const SizedBox(height: 8), _field(supportDetails, 'د ستونزې وضاحت', lines: 4),
      FilledButton(onPressed: busy ? null : createSupport, child: Text(s('د ملاتړ غوښتنه ولېږئ'))),
      const Divider(height: 28),
      Text(s('د جعل هویت راپور'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      _field(reportHandle, 'د راپور شوي حساب @کارن نوم'),
      const SizedBox(height: 8), _field(reportUrl, 'د حساب لینک (اختیاري)'),
      const SizedBox(height: 8), _field(reportEvidence, 'د ثبوت لینک (اختیاري)'),
      const SizedBox(height: 8), _field(reportDetails, 'د جعل وضاحت', lines: 3),
      FilledButton.tonal(onPressed: busy ? null : createImpersonationReport, child: Text(s('د جعل راپور ولېږئ'))),
      const Divider(height: 28),
      Text(s('زما د ملاتړ غوښتنې'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ...tickets.map((raw) { final t=RasanayApi.map(raw); return Card(child: ListTile(
        title: Text(RasanayApi.str(t['subject'])), subtitle: Text('${t['status']} · ${t['priority']}'),
      )); }),
      Text(s('زما د جعل راپورونه'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ...reports.map((raw) { final r=RasanayApi.map(raw); return Card(child: ListTile(
        title: Text('@${RasanayApi.str(r['target_handle'])}'),
        subtitle: Text(RasanayApi.str(r['status']) + ' · ' + RasanayApi.str(r['staff_note'])),
      )); }),
      _error(errorAccount, loadAccountTools),
      if (loadingAccount) const LinearProgressIndicator(),
      
    ]));

  List<Widget> _adminQueueWidgets() {
    final out = <Widget>[];
    void add(String type, List<dynamic> items) {
      for (final raw in items) {
        final item = RasanayApi.map(raw);
        final id = RasanayApi.str(item['id']);
        final title = type == 'gift' ? '${item['tier']} · ${item['amount_afn']} AFN' : type == 'support' ? RasanayApi.str(item['subject']) : type == 'verification' ? '${RasanayApi.str(item['full_name'])} · ${RasanayApi.str(item['tier'])}' : type == 'sponsored' ? RasanayApi.str(item['text'],'سپانسر شوی پوسټ') : '@${RasanayApi.str(item['target_handle'])}';
        out.add(Card(child: ListTile(
          title: Text(title), subtitle: Text('${item['status']} · #$id'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (type == 'gift')
              IconButton(
                tooltip: s('رسید وګورئ'),
                icon: const Icon(Icons.receipt_long_outlined),
                onPressed: () async {
                  try {
                    final bytes = await widget.api.adminPaymentReceipt(id, type: 'premium_gift');
                    if (!mounted) return;
                    await showDialog<void>(context: context, builder: (dialogContext) =>
                      Dialog(child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))));
                  } catch (e) { toast(e); }
                },
              ),
            PopupMenuButton<String>(
            onSelected: (action) async {
              try {
                if (type == 'verification') await widget.api.adminVerificationAction(requestId:id,action:action,reason:'اداري VIP ارزونه'); else if (type == 'sponsored') await widget.api.adminSponsoredAction(id:id,action:action,note:'اداري VIP ارزونه'); else await widget.api.premiumParityAdminAction(type:type,id:id,action:action);
                adminQueue = await widget.api.premiumParityAdminQueue();
                if (mounted) setState(() {});
              } catch (e) { toast(e); }
            },
            itemBuilder: (_) => [
              if (type == 'gift' || type == 'verification' || type == 'sponsored') PopupMenuItem(value:'approve',child:Text('تایید')),
              if (type == 'gift' || type == 'verification' || type == 'sponsored') PopupMenuItem(value:'reject',child:Text('ردول')),
              if (type == 'support') PopupMenuItem(value:'in_progress',child:Text('تر کار لاندې')),
              if (type == 'support') PopupMenuItem(value:'resolve',child:Text('حل شو')),
              if (type == 'impersonation') PopupMenuItem(value:'review',child:Text('ارزونه')),
              if (type == 'impersonation') const PopupMenuItem(value:'resolve',child:Text('حل شو')),
              if (type == 'impersonation') const PopupMenuItem(value:'reject',child:Text('ردول')),
            ],
            ),
          ]),
        )));
      }
    }
    final verification = RasanayApi.list(adminQueue['verification']); final support = RasanayApi.list(adminQueue['support']); final impersonation = RasanayApi.list(adminQueue['impersonation']); final gifts = RasanayApi.list(adminQueue['gifts']); final sponsored = RasanayApi.list(adminQueue['sponsored']);
    final total = verification.length + support.length + impersonation.length + gifts.length + sponsored.length;
    out.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('اداري VIP · $total پاتې غوښتنې', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17))));
    out.add(Wrap(spacing: 8, runSpacing: 8, children: [for (final stat in <MapEntry<String,int>>[MapEntry('تایید',verification.length),MapEntry('ملاتړ',support.length),MapEntry('جعل راپورونه',impersonation.length),MapEntry('ډالۍ او سپانسر',gifts.length+sponsored.length)]) SizedBox(width:145,child:Card(color:const Color(0xFF141920),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${stat.value}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),Text(stat.key,softWrap:true)]))))]));
    add('verification',verification); add('gift',gifts); add('support',support); add('impersonation',impersonation); add('sponsored',sponsored); return out;
  }

  Widget _adminVipTab() => RefreshIndicator(
    onRefresh: loadAdminQueue,
    child: ListView(padding: const EdgeInsets.all(14), children: _adminQueueWidgets()),
  );

  Widget _giftTab() {
    final amount = giftTier == 'gold'
      ? (giftPeriod == 'year' ? 12000 : 1000)
      : (giftPeriod == 'year' ? 6000 : 500);
    return RefreshIndicator(onRefresh: loadAccountTools, child: ListView(
      padding: const EdgeInsets.all(14), children: [
        Text(s('د نښې ډالۍ'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        _field(giftHandle, 'د اخیستونکي @کارن نوم'),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: giftTier, decoration: InputDecoration(labelText: s('د ډالۍ نښه')),
          items: [DropdownMenuItem(value:'gold',child:Text(s('طلايي · سازمان'))),
            DropdownMenuItem(value:'gray',child:Text(s('Gray · دولتي/څو اړخیز')))],
          onChanged: (v) { if (v != null) setState(() => giftTier = v); },
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: giftPeriod, decoration: InputDecoration(labelText: s('موده')),
          items: [DropdownMenuItem(value:'month',child:Text(s('میاشتنی'))),
            DropdownMenuItem(value:'year',child:Text(s('کلنی')))],
          onChanged: (v) { if (v != null) setState(() => giftPeriod = v); },
        ),
        const SizedBox(height: 8),
        Text('$amount AFN', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        OutlinedButton.icon(
          onPressed: busy ? null : () async {
            try { final data = await _receiptDataUri(); if (data.isNotEmpty && mounted) setState(() => giftReceipt = data); }
            catch (e) { toast(e); }
          },
          icon: Icon(giftReceipt == null ? Icons.receipt_long : Icons.check_circle),
          label: Text(s(giftReceipt == null ? 'د بانکي رسید انځور وټاکئ' : 'رسید ټاکل شوی')),
        ),
        FilledButton(onPressed: busy ? null : createGift, child: Text(s('ډالۍ د تایید لپاره ولېږئ'))),
        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
        Text(s('ماته ډالۍ شوې نښې'), style: const TextStyle(fontWeight: FontWeight.w800)),
        ...gifts.map((raw) {
          final g = RasanayApi.map(raw);
          final status = RasanayApi.str(g['status']);
          return Card(child: ListTile(
            leading: const Icon(Icons.card_giftcard),
            title: Text('${RasanayApi.str(g['tier']).toUpperCase()} · ${RasanayApi.str(g['period'])}'),
            subtitle: Text('${RasanayApi.str(g['sender'] is Map ? RasanayApi.map(g['sender'])['name'] : '')} · $status'),
            trailing: status == 'approved' ? TextButton(
              onPressed: () => toast('ډالۍ تایید شوې ده؛ د Verification فورم کې د ډالۍ #${RasanayApi.str(g['id'])} وټاکئ.'),
              child: Text(s('تایید شوې')),
            ) : null,
          ));
        }),
      ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(s('پریمیم وسایل')),
      bottom: TabBar(controller: tabs, isScrollable: true, tabs: [
        Tab(text: s('Articles')), Tab(text: s('Radar')), Tab(text: s('Media')),
        Tab(text: s('Support')), Tab(text: s('Gifts')),
        if (isAdmin) Tab(text: s('اداري VIP')),
      ]),
    ),
    body: TabBarView(controller: tabs, children: [
      _articleTab(), _radarTab(), _mediaTab(), _accountTab(), _giftTab(),
      if (isAdmin) _adminVipTab(),
    ]),
  );
}
