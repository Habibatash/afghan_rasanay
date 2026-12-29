import 'app_utils.dart' show Text, tr, showAppSnackBar, CreatorReadiness;
import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'api_client.dart';

class CreatorDashboardPage extends StatefulWidget {
  const CreatorDashboardPage({super.key, required this.api, required this.currentUser, this.creator});
  final RasanayApi api;
  final Map<String, dynamic> currentUser;
  final Map<String, dynamic>? creator;
  @override
  State<CreatorDashboardPage> createState() => _CreatorDashboardPageState();
}

class _CreatorDashboardPageState extends State<CreatorDashboardPage> {
  int _epoch = 0;
  final amount = TextEditingController();
  final note = TextEditingController();
  final payoutDetails = TextEditingController();
  final picker = ImagePicker();
  Map<String, dynamic> dashboard = {};
  String receipt = '', plan = 'month', payoutMethod = 'bank';
  bool subscription = false, loading = true, busy = false;
  String? error;

  bool get isOwner => widget.creator == null ||
      RasanayApi.str(widget.creator?['id']) == RasanayApi.str(widget.currentUser['id']);
  String get creatorId => RasanayApi.str(widget.creator?['id'], RasanayApi.str(widget.currentUser['id']));
  String get creatorName => RasanayApi.str(widget.creator?['n'], RasanayApi.str(widget.creator?['name'], 'جوړوونکی'));

  @override
  void initState() { super.initState();
    _epoch = widget.api.swrEpoch;
    final c = widget.api.swr['creator'];
    if (c != null) { dashboard = c; loading = false; }
 if (isOwner) load(); }

  void toast(Object value) {
    if (mounted) showAppSnackBar(context, '$value');
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      if (isOwner) {
        final readiness = await widget.api.creatorReadiness();
        final status = CreatorReadiness.fromMap(readiness);
        if (!status.age18Plus) {
          if (mounted) setState(() {
            dashboard = {'readiness': readiness};
            loading = false;
            error = null;
          });
          return;
        }
      }
      final value = await widget.api.creatorDashboard();
      if (mounted) setState(() { dashboard = value; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = '$e'; });
    }
  }

  Future<String> _compressReceipt(XFile file) async {
    final sourceBytes = await file.readAsBytes();
    if (sourceBytes.isEmpty) throw const ApiException('د رسید انځور تش دی.');
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) throw const ApiException('د رسید انځور د لوستلو وړ نه دی.');
    img.Image image = decoded;
    if (image.width > 1440 || image.height > 1440) {
      image = img.copyResize(
        image,
        width: image.width >= image.height ? 1440 : null,
        height: image.height > image.width ? 1440 : null,
        interpolation: img.Interpolation.average,
      );
    }
    var quality = 82;
    var output = img.encodeJpg(image, quality: quality);
    while (output.length > 300000 && quality > 38) {
      quality = (quality - 7).clamp(38, 100).toInt();
      output = img.encodeJpg(image, quality: quality);
    }
    while (output.length > 300000 && image.width > 480 && image.height > 480) {
      image = img.copyResize(
        image,
        width: (image.width * .82).round(),
        height: (image.height * .82).round(),
        interpolation: img.Interpolation.average,
      );
      output = img.encodeJpg(image, quality: 48);
    }
    if (output.length > 360000) {
      throw const ApiException('د رسید انځور نه شو کوچنی کېدای؛ یو بل انځور وټاکئ.');
    }
    final dataUri = 'data:image/jpeg;base64,' + base64Encode(output);
    if (dataUri.length > 900000) {
      throw const ApiException('د رسید انځور د سرور له ټاکلي حد څخه لوی دی.');
    }
    return dataUri;
  }

  Future<void> pickReceipt() async {
    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (file == null) return;
      final dataUri = await _compressReceipt(file);
      if (mounted) setState(() => receipt = dataUri);
    } catch (e) { toast(e); }
  }

  Future<void> sendSupport() async {
    final value = int.tryParse(amount.text.trim());
    if (value == null || value < 50 || receipt.isEmpty) { toast('اندازه او د بانکي رسید انځور وټاکئ.'); return; }
    setState(() => busy = true);
    try {
      if (subscription) {
        await widget.api.creatorSubscribe(creatorId: creatorId, plan: plan, amountAfN: value, receiptDataUri: receipt);
      } else {
        await widget.api.creatorTip(creatorId: creatorId, amountAfN: value, receiptDataUri: receipt, note: note.text.trim());
      }
      amount.clear(); note.clear();
      if (mounted) setState(() => receipt = '');
      toast('غوښتنه ثبت شوه؛ د ادارې د رسید تایید ته په تمه ده.');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> requestPayout() async {
    final value = int.tryParse(amount.text.trim());
    if (value == null || value < 500 || payoutDetails.text.trim().length < 5) { toast('د پیسو اندازه او د ترلاسه کولو معلومات سم ولیکئ.'); return; }
    setState(() => busy = true);
    try {
      await widget.api.creatorPayoutRequest(amountAfN: value, method: payoutMethod, destinationDetails: payoutDetails.text.trim());
      amount.clear(); payoutDetails.clear(); await load();
      toast('د پیسو ایستلو غوښتنه ثبت شوه.');
    } catch (e) { toast(e); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Widget metric(String label, Object value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      Icon(icon), const SizedBox(width: 10), Expanded(child: Text(label)),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.bold)),
    ])),
  );

  @override
  Widget build(BuildContext context) {
    if (!isOwner) {
      return Scaffold(
        appBar: AppBar(title: const Text('د جوړوونکي ملاتړ')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Icon(Icons.favorite_outline, size: 48),
          const SizedBox(height: 8),
          Text(creatorName + ' ته ملاتړ', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          const SizedBox(height: 15),
          TextField(controller: amount, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('اندازه په افغانیو'), border: OutlineInputBorder())),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('یو ځل ملاتړ')), ButtonSegment(value: true, label: Text('د جوړوونکي ګډون'))],
            selected: <bool>{subscription},
            onSelectionChanged: busy ? null : (v) => setState(() => subscription = v.first),
          ),
          if (subscription)
            DropdownButtonFormField<String>(
              value: plan, decoration: InputDecoration(labelText: tr('د ګډون موده')),
              items: const [DropdownMenuItem(value: 'month', child: Text('میاشتنی')), DropdownMenuItem(value: 'year', child: Text('کلنی'))],
              onChanged: busy ? null : (v) { if (v != null) setState(() => plan = v); },
            )
          else
            TextField(controller: note, maxLength: 240, decoration: InputDecoration(labelText: tr('یادونه (اختیاري)'))),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: busy ? null : pickReceipt,
            icon: Icon(receipt.isEmpty ? Icons.receipt_long_outlined : Icons.check_circle_outline),
            label: Text(receipt.isEmpty ? 'د بانکي رسید انځور وټاکئ' : 'رسید ټاکل شوی')),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : sendSupport, child: Text(busy ? 'لږ صبر وکړئ...' : 'د تایید لپاره غوښتنه ولېږئ')),
          const SizedBox(height: 12),
          const Text('رسید به د ادارې له خوا په لاس وکتل شي. تر تایید مخکې پیسې عاید نه ګڼل کېږي.', textAlign: TextAlign.center),
        ]),
      );
    }
    final readiness = CreatorReadiness.fromMap(RasanayApi.map(dashboard['readiness']));
    if (!loading && error == null && !readiness.age18Plus) {
      final message = readiness.ageKnown
          ? tr('د جوړوونکي عاید یوازې د ۱۸ کلونو او پورته عمر لپاره دی.')
          : tr('د زېږېدو نېټه نه ده ثبت شوې؛ د عمر شرط نه شي تاییدېدای.');
      return Scaffold(
        appBar: AppBar(title: Text(tr('د جوړوونکي ډشبورډ'))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline, size: 34),
              const SizedBox(height: 10),
              Text(message, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(tr('د جوړوونکي عاید یوازې د ۱۸ کلونو او پورته عمر لپاره دی.')),
            ],
          ))),
          OutlinedButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: Text(tr('بیا هڅه'))),
        ]),
      );
    }
    final metrics = RasanayApi.map(dashboard['metrics']);
    final eligibility = RasanayApi.map(dashboard['eligibility']);
    final earnings = RasanayApi.map(dashboard['earnings']);
    final eligible = eligibility['eligible'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('د جوړوونکي ډشبورډ'),
        actions: [IconButton(onPressed: loading ? null : load, icon: const Icon(Icons.refresh))]),
      body: loading ? Column(children: [
            const LinearProgressIndicator(minHeight: 2),
            const Expanded(child: Center(child: Text('د جوړوونکي معلومات لوستل کېږي...'))),
          ])
        : error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(error!, textAlign: TextAlign.center),
            FilledButton.tonal(onPressed: load, child: const Text('بیا هڅه')),
          ]))
        : RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(14), children: [
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(eligible ? Icons.check_circle : Icons.hourglass_bottom, color: eligible ? Colors.green : null),
                const SizedBox(width: 8),
                Expanded(child: Text(eligible ? 'Original Content Rewards: وړ' : 'Original Content Rewards: د شرایطو په تمه', style: const TextStyle(fontWeight: FontWeight.bold))),
              ]),
              const SizedBox(height: 8),
              const Text('Original Content Rewards: ۵۰۰ تایید شوي Followers او ۵۰۰٬۰۰۰ Home Timeline impressions په تېرو ۹۰ ورځو کې.'),
              const SizedBox(height: 6),
              const Text('Creator Subscriptions: ۲٬۰۰۰ تایید شوي Followers او ۵٬۰۰۰٬۰۰۰ organic Home impressions په تېرو ۹۰ ورځو کې.'),
              const SizedBox(height: 6),
              const Text('یادونه: د دولت/سیاست رسمي حسابونه د X د Creator Rewards د وړتیا له پروګرامه بهر دي؛ د عمر شرط ۱۸+ دی.'),
            ]))),
            metric('ټول تعقیبوونکي', metrics['followers'] ?? 0, Icons.people_outline),
            metric('تایید شوي تعقیبوونکي', metrics['verified_followers'] ?? 0, Icons.verified_user_outlined),
            metric('Home Timeline impressions (۹۰ ورځې)', metrics['home_impressions_90d'] ?? 0, Icons.visibility_outlined),
            metric('تعاملات', metrics['engagement'] ?? 0, Icons.insights_outlined),
            const SizedBox(height: 8),
            const Text('عاید او پیسې', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            metric('ټول تایید شوی عاید', RasanayApi.str(earnings['gross_approved']) + ' افغانۍ', Icons.account_balance_wallet_outlined),
            metric('د ایستلو وړ اندازه', RasanayApi.str(earnings['available_afn']) + ' افغانۍ', Icons.payments_outlined),
            metric('فعال ګډونوال', earnings['active_subscribers'] ?? 0, Icons.card_membership),
            const Divider(height: 28),
            const Text('وروستی ملاتړ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            if (RasanayApi.list(dashboard['recent_tips']).isEmpty)
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.favorite_border),
                title: Text('تر اوسه مستقیم ملاتړ نشته.'),
              )
            else
              ...RasanayApi.list(dashboard['recent_tips']).map((raw) {
                final item = RasanayApi.map(raw);
                final supporter = RasanayApi.map(item['supporter']);
                final status = RasanayApi.str(item['status']);
                final statusLabel = status == 'approved' ? 'تایید شوی'
                    : status == 'rejected' ? 'رد شوی' : 'د تایید په تمه';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.favorite_outline),
                  title: Text(RasanayApi.str(supporter['name'], 'ملاتړی') +
                      ' · ' + RasanayApi.str(item['amount_afn']) + ' افغانۍ'),
                  subtitle: Row(children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text('@' + RasanayApi.str(supporter['handle'])),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text('· ' + statusLabel)),
                  ]),
                );
              }),
            const SizedBox(height: 8),
            const Text('د جوړوونکي ګډونونه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            if (RasanayApi.list(dashboard['recent_subscriptions']).isEmpty)
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.card_membership_outlined),
                title: Text('تر اوسه ګډون نه دی ثبت شوی.'),
              )
            else
              ...RasanayApi.list(dashboard['recent_subscriptions']).map((raw) {
                final item = RasanayApi.map(raw);
                final supporter = RasanayApi.map(item['supporter']);
                final status = RasanayApi.str(item['status']);
                final statusLabel = status == 'approved' ? 'فعال / تایید شوی'
                    : status == 'rejected' ? 'رد شوی'
                    : status == 'expired' ? 'پای ته رسېدلی' : 'د تایید په تمه';
                final planLabel = RasanayApi.str(item['plan']) == 'year' ? 'کلنی' : 'میاشتنی';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.card_membership_outlined),
                  title: Text(RasanayApi.str(supporter['name'], 'ګډونوال') +
                      ' · ' + RasanayApi.str(item['amount_afn']) + ' افغانۍ'),
                  subtitle: Row(children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text('@' + RasanayApi.str(supporter['handle'])),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text('· ' + planLabel + ' · ' + statusLabel)),
                  ]),
                );
              }),
            const Divider(height: 28),
            const Text('د پیسو ایستلو غوښتنه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            TextField(controller: amount, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('اندازه په افغانیو'), border: OutlineInputBorder())),
            const SizedBox(height: 9),
            DropdownButtonFormField<String>(
              value: payoutMethod, decoration: InputDecoration(labelText: tr('د ترلاسه کولو لاره')),
              items: const [
                DropdownMenuItem(value: 'bank', child: Text('بانکي حساب')),
                DropdownMenuItem(value: 'hawala', child: Text('حواله')),
                DropdownMenuItem(value: 'mobile_money', child: Text('موبایل پیسې')),
                DropdownMenuItem(value: 'other', child: Text('بله لاره')),
              ],
              onChanged: busy ? null : (v) { if (v != null) setState(() => payoutMethod = v); },
            ),
            const SizedBox(height: 9),
            TextField(controller: payoutDetails, maxLines: 2,
              decoration: InputDecoration(labelText: tr('د ترلاسه کولو معلومات'), border: OutlineInputBorder())),
            const SizedBox(height: 10),
            FilledButton(onPressed: busy ? null : requestPayout,
              child: Text(busy ? 'لږ صبر وکړئ...' : 'د پیسو ایستلو غوښتنه ولېږئ')),
            const SizedBox(height: 18),
            const Text('د پیسو ایستلو تاریخچه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            ...RasanayApi.list(dashboard['payout_requests']).map((raw) {
              final payout = RasanayApi.map(raw);
              return ListTile(contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(RasanayApi.str(payout['amount_afn']) + ' افغانۍ'),
                subtitle: Text('حالت: ' + RasanayApi.str(payout['status']) + ' · ' + RasanayApi.str(payout['method'])),
              );
            }),
          ])),
    );
  }

  @override
  void dispose() {
    // Only the signed-in creator's dashboard belongs in this account cache.
    // A public creator-support form must never overwrite the owner's dashboard.
    if (isOwner && _epoch == widget.api.swrEpoch && dashboard.isNotEmpty) {
      widget.api.swr['creator'] = dashboard;
    }
    amount.dispose();
    note.dispose();
    payoutDetails.dispose();
    super.dispose();
  }
}
