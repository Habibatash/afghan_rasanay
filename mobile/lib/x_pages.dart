import 'package:flutter/material.dart';

import 'app_utils.dart' as app;

typedef AddAccountAction = Future<void> Function({bool? signup});
typedef SwitchAccountAction = Future<void> Function(String handle);

class AccountSwitcherSheet {
  AccountSwitcherSheet._();

  static Future<void> show(
    BuildContext context, {
    required String currentHandle,
    required SwitchAccountAction onSwitch,
    required AddAccountAction onAddAccount,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AccountSwitcherContent(
        currentHandle: currentHandle,
        onSwitch: onSwitch,
        onAddAccount: onAddAccount,
      ),
    );
  }
}

class _AccountSwitcherContent extends StatefulWidget {
  const _AccountSwitcherContent({
    required this.currentHandle,
    required this.onSwitch,
    required this.onAddAccount,
  });

  final String currentHandle;
  final SwitchAccountAction onSwitch;
  final AddAccountAction onAddAccount;

  @override
  State<_AccountSwitcherContent> createState() =>
      _AccountSwitcherContentState();
}

class _AccountSwitcherContentState extends State<_AccountSwitcherContent> {
  List<Map<String, dynamic>> accounts = [];
  bool loading = true;
  String? switching;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await app.SavedAccountStore.all();
    if (mounted) {
      setState(() {
        accounts = values;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .72,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: app.Text(
                    'خوندي شوي حسابونه',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ),
                if (loading)
                  const Center(child: CircularProgressIndicator())
                else if (accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: app.Text('تر اوسه خوندي شوی حساب نشته.'),
                  )
                else
                  ...accounts.map((account) {
                    final handle = (account['handle'] ?? '').toString();
                    final isCurrent =
                        handle.toLowerCase() == widget.currentHandle.toLowerCase();
                    final isSwitching = switching == handle;
                    return ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: app.VerifiedName.fromUser(
                        account,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('@' + handle),
                        ),
                      ),
                      trailing: isCurrent
                          ? const Chip(label: app.Text('اوسنی حساب'))
                          : isSwitching
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : IconButton(
                                  tooltip: app.tr('دې حساب ته اوښتل'),
                                  icon: const Icon(Icons.switch_account),
                                  onPressed: () async {
                                    setState(() => switching = handle);
                                    try {
                                      await widget.onSwitch(handle);
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                      }
                                    } catch (error) {
                                      if (context.mounted) {
                                        app.showAppSnackBar(context, error.toString());
                                      }
                                    } finally {
                                      if (mounted) {
                                        setState(() => switching = null);
                                      }
                                    }
                                  },
                                ),
                    );
                  }),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1),
                  title: const app.Text('بل حساب ورزیات کړئ'),
                  onTap: () async {
                    Navigator.pop(context);
                    await widget.onAddAccount(signup: false);
                    await _load();
                  },
                ),
              ],
            ),
          ),
        ),
      );
}

class AboutAccountPage extends StatelessWidget {
  const AboutAccountPage({
    super.key,
    required this.user,
    this.calendar = 'gregorian',
  });

  final Map<String, dynamic> user;
  final String calendar;

  @override
  Widget build(BuildContext context) {
    final verified = user['v'] == true || user['v'] == 1 || user['v'] == '1';
    final joined = user['created'] ?? user['created_at'] ?? user['joined_at'];
    final verifiedAt = user['verified_at'];
    final country = (user['country'] ?? user['region'] ?? user['location'] ?? '')
        .toString()
        .trim();
    final changeCount = user['handle_changes'] ?? user['username_changes'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: const app.Text('د حساب په اړه')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: Icon(Icons.info_outline_rounded, size: 38)),
          const SizedBox(height: 12),
          Center(
            child: app.VerifiedName(
              name: (user['n'] ?? '').toString(),
              verified: verified,
              verifiedTier: (user['verified_tier'] ?? 'blue').toString(),
              miniBadge: (user['mini_badge'] ?? '').toString(),
              miniBadgeLogo: (user['organization_logo'] ?? '').toString(),
              isSpokesperson: user['is_spokesperson'] == true || user['is_spokesperson'] == 1 || user['is_spokesperson'] == '1',
              organizationName: (user['organization_name'] ?? '').toString(),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              '@' + (user['h'] ?? '').toString(),
              textDirection: TextDirection.ltr,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ),
          const SizedBox(height: 18),
          _AccountInfoRow(
            icon: Icons.calendar_month_outlined,
            label: 'حساب کله جوړ شوی',
            value: app.formatCalendarDate(joined, calendar: calendar),
          ),
          _AccountInfoRow(
            icon: Icons.public_outlined,
            label: 'هېواد / سیمه',
            value: country.isEmpty ? 'افغانستان' : country,
          ),
          _AccountInfoRow(
            icon: verified ? Icons.verified : Icons.verified_outlined,
            label: 'د تایید حالت',
            value: verified ? 'تایید شوی' : 'لا تایید شوی نه دی',
            valueColor: verified ? const Color(0xFF1D9BF0) : null,
          ),
          if (verifiedAt != null)
            _AccountInfoRow(
              icon: Icons.event_available_outlined,
              label: 'د تایید نېټه',
              value: app.formatCalendarDate(verifiedAt, calendar: calendar),
            ),
          _AccountInfoRow(
            icon: Icons.edit_outlined,
            label: 'د کارن نوم بدلونونه',
            value: app.localizeDigits(changeCount.toString()),
          ),
        ],
      ),
    );
  }
}

class _AccountInfoRow extends StatelessWidget {
  const _AccountInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 9),
        child: ListTile(
          leading: Icon(icon),
          title: app.Text(label),
          subtitle: app.Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
}
