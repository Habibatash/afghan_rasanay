import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'api_client.dart';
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
    tabs = TabController(length: 5, vsync: this);
    loadArticles();
    loadAccountTools();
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

  Future<void> createArticle({String? id, String title = '', String excerpt = '', String body = ''}) async {
    final titleController = TextEditingController(text: title);
    final excerptController = TextEditingController(text: excerpt);
    final bodyController = TextEditingController(text: body);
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
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } catch (e) { toast(e); }
          }, child: Text(s('ثبتول'))),
        ],
      )),
    );
    titleController.dispose(); excerptController.dispose(); bodyController.dispose();
    if (saved == true) { await loadArticles(); toast('مقاله خوندي شوه.'); }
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
      Text(s('د X-style Articles د خپرولو مرکز'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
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
                content: SizedBox(width: 560, child: SingleChildScrollView(child:
                  Text(RasanayApi.str(detail['body'])))),
                actions: [
                  if (own && isPremiumPlus) TextButton(onPressed: () {
                    Navigator.pop(ctx);
                    createArticle(id: RasanayApi.str(detail['id']),
                      title: RasanayApi.str(detail['title']), excerpt: RasanayApi.str(detail['excerpt']),
                      body: RasanayApi.str(detail['body']));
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
      subtitle: Text(s('د پرمختللي لټون لپاره Gold یا Gray فعال کړئ.')),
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
      Text(s('Media Studio · د رسنیو کتابتون'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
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
        return Card(child: ListTile(
          leading: Icon(video.isNotEmpty ? Icons.video_library_outlined : Icons.image_outlined),
          title: Text(RasanayApi.str(p['text']).isEmpty ? s('بې سرلیکه رسنۍ') : RasanayApi.str(p['text']),
            maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(video.isNotEmpty ? video : image, maxLines: 1, overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr),
          trailing: TextButton(onPressed: () => toast(s('د رسنۍ اصلي پوسټ په پروفایل کې وګورئ.')),
            child: Text(s('پوسټ'))),
        ));
      }),
    ]));

  Widget _accountTab() => RefreshIndicator(onRefresh: loadAccountTools, child: ListView(
    padding: const EdgeInsets.all(14), children: [
      Text(s('VIP Support · لومړیتوب ملاتړ'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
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
      if (isAdmin) ...[
        const Divider(height: 28),
        SwitchListTile(
          value: showAdminQueue, title: Text(s('د ادارې Premium کتار')),
          onChanged: (v) async {
            setState(() => showAdminQueue = v);
            if (v) {
              try { adminQueue = await widget.api.premiumParityAdminQueue(); if (mounted) setState(() {}); }
              catch (e) { toast(e); }
            }
          },
        ),
        if (showAdminQueue) ..._adminQueueWidgets(),
      ],
    ]));

  List<Widget> _adminQueueWidgets() {
    final out = <Widget>[];
    void add(String type, List<dynamic> items) {
      for (final raw in items) {
        final item = RasanayApi.map(raw);
        final id = RasanayApi.str(item['id']);
        final title = type == 'gift' ? '${item['tier']} · ${item['amount_afn']} AFN'
          : type == 'support' ? RasanayApi.str(item['subject']) : '@${RasanayApi.str(item['target_handle'])}';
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
                await widget.api.premiumParityAdminAction(type: type, id: id, action: action);
                adminQueue = await widget.api.premiumParityAdminQueue();
                if (mounted) setState(() {});
              } catch (e) { toast(e); }
            },
            itemBuilder: (_) => [
              if (type == 'gift') PopupMenuItem(value:'approve',child:Text('Approve')),
              if (type == 'gift') PopupMenuItem(value:'reject',child:Text('Reject')),
              if (type == 'support') PopupMenuItem(value:'in_progress',child:Text('In progress')),
              if (type == 'support') PopupMenuItem(value:'resolve',child:Text('Resolve')),
              if (type == 'impersonation') PopupMenuItem(value:'review',child:Text('Review')),
              if (type == 'impersonation') const PopupMenuItem(value:'resolve',child:Text('Resolve')),
              if (type == 'impersonation') const PopupMenuItem(value:'reject',child:Text('Reject')),
            ],
            ),
          ]),
        )));
      }
    }
    add('gift', RasanayApi.list(adminQueue['gifts']));
    add('support', RasanayApi.list(adminQueue['support']));
    add('impersonation', RasanayApi.list(adminQueue['impersonation']));
    return out;
  }

  Widget _giftTab() {
    final amount = giftTier == 'gold'
      ? (giftPeriod == 'year' ? 12000 : 1000)
      : (giftPeriod == 'year' ? 6000 : 500);
    return RefreshIndicator(onRefresh: loadAccountTools, child: ListView(
      padding: const EdgeInsets.all(14), children: [
        Text(s('Premium Gifting · د نښې ډالۍ'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        _field(giftHandle, 'د اخیستونکي @کارن نوم'),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: giftTier, decoration: InputDecoration(labelText: s('د ډالۍ نښه')),
          items: [DropdownMenuItem(value:'gold',child:Text(s('Gold · سازمان'))),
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
      title: Text(s('Premium Tools')),
      bottom: TabBar(controller: tabs, isScrollable: true, tabs: [
        Tab(text: s('Articles')), Tab(text: s('Radar')), Tab(text: s('Media')),
        Tab(text: s('Support')), Tab(text: s('Gifts')),
      ]),
    ),
    body: TabBarView(controller: tabs, children: [
      _articleTab(), _radarTab(), _mediaTab(), _accountTab(), _giftTab(),
    ]),
  );
}
