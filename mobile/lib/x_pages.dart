import 'package:flutter/material.dart' hide Text;

import 'api_client.dart';
import 'app_utils.dart' as app;
import 'app_utils.dart' show Text;

/// Shared X-style settings controls used by the settings and privacy screens.
class XSettingsSearchPill extends StatelessWidget {
  const XSettingsSearchPill({super.key, required this.controller, required this.hintText, required this.onChanged});
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF202327) : const Color(0xFFF1F3F4);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: Theme.of(context).hintColor),
        filled: true,
        fillColor: fill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
    );
  }
}

class XSettingsRow extends StatelessWidget {
  const XSettingsRow({super.key, required this.title, required this.icon, required this.onTap, this.subtitle, this.trailingText, this.iconColor});
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final String? subtitle;
  final String? trailingText;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final chevron = Icon(
      app.AppLanguage.direction == TextDirection.rtl ? Icons.chevron_left : Icons.chevron_right,
      color: Theme.of(context).hintColor.withOpacity(0.85),
      size: 20,
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
      minVerticalPadding: 14,
      leading: Icon(icon, color: iconColor ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.88), size: 22),
      title: Text(
        app.tr(title),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
      ),
      subtitle: subtitle == null ? null : Directionality(
        textDirection: subtitle!.startsWith('@') ? TextDirection.ltr : app.AppLanguage.direction,
        child: Text(subtitle!, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
      ),
      trailing: trailingText == null
          ? chevron
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: trailingText!.startsWith('@') ? TextDirection.ltr : app.AppLanguage.direction,
                  child: Text(
                    trailingText!,
                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 4),
                chevron,
              ],
            ),
      onTap: onTap,
    );
  }
}

class XSettingsOutlinePill extends StatelessWidget {
  const XSettingsOutlinePill({super.key, required this.label, required this.onPressed, required this.color});
  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color, width: 1.15),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      minimumSize: const Size(0, 34),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    ),
    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}

class XSettingsFloatingAddPill extends StatelessWidget {
  const XSettingsFloatingAddPill({super.key, required this.onPressed, required this.tooltip});
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: onPressed == null ? Theme.of(context).disabledColor : Theme.of(context).colorScheme.primary,
      elevation: onPressed == null ? 0 : 2,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          width: 64,
          height: 46,
          child: Icon(Icons.add_rounded, size: 26, color: Theme.of(context).colorScheme.onPrimary),
        ),
      ),
    ),
  );
}

/// Monochrome X-style bottom-sheet shell for settings sub-screens.
class XSettingsBottomSheet {
  XSettingsBottomSheet._();

  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    double heightFactor = .9,
  }) {
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final surface = dark ? Colors.black : Colors.white;
    final foreground = dark ? Colors.white : Colors.black;
    final divider = dark ? const Color(0xFF2F3336) : const Color(0xFFE1E8ED);
    final sheetTheme = base.copyWith(
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      dividerColor: divider,
      colorScheme: base.colorScheme.copyWith(
        primary: foreground,
        onPrimary: surface,
        primaryContainer: divider,
        onPrimaryContainer: foreground,
        secondary: foreground,
        onSecondary: surface,
        secondaryContainer: divider,
        onSecondaryContainer: foreground,
        tertiary: foreground,
        onTertiary: surface,
        tertiaryContainer: divider,
        onTertiaryContainer: foreground,
        surface: surface,
        onSurface: foreground,
        outline: divider,
        surfaceTint: Colors.transparent,
      ),
      textTheme: base.textTheme.apply(bodyColor: foreground, displayColor: foreground),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: surface,
        foregroundColor: foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      iconTheme: base.iconTheme.copyWith(color: foreground),
      listTileTheme: base.listTileTheme.copyWith(iconColor: foreground, textColor: foreground),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: divider,
        selectedColor: divider,
        disabledColor: divider,
        labelStyle: base.textTheme.labelLarge?.copyWith(color: foreground),
        side: BorderSide(color: divider),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: divider,
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: foreground),
        ),
        floatingLabelStyle: TextStyle(color: foreground),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: divider),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: foreground)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: foreground, side: BorderSide(color: divider)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: foreground, foregroundColor: surface),
      ),
    );
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => Theme(
        data: sheetTheme,
        child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * heightFactor, child: child),
      ),
    );
  }
}

typedef AddAccountAction = Future<void> Function({bool? signup});
typedef SwitchAccountAction = Future<void> Function(String handle);

class AccountSwitcherSheet {
  AccountSwitcherSheet._();

  static Future<void> show(
    BuildContext context, {
    required RasanayApi api,
    required String currentHandle,
    required SwitchAccountAction onSwitch,
    required AddAccountAction onAddAccount,
  }) async {
    Object? failure;
    try {
      final addAccount = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: false,
        useSafeArea: true,
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.black
            : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (sheetContext) => _AccountSwitcherContent(
          api: api,
          currentHandle: currentHandle,
          onSwitch: onSwitch,
          onAddAccount: () => Navigator.of(sheetContext).pop(true),
        ),
      );
      // The sheet closes before the root navigator opens AuthPage.
      // A separate account key preserves all previously saved sessions.
      if (addAccount == true && context.mounted) {
        await onAddAccount(signup: false);
      }
    } catch (error) {
      failure = error;
    }
    if (failure != null && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(app.tr('د حساب ورزیاتولو ستونزه')),
          content: Text(app.tr('د حساب د پرانیستلو پر مهال تېروتنه') + ': ' + failure.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(app.tr('تړل')),
            ),
          ],
        ),
      );
    }
  }
}

class _AccountSwitcherContent extends StatefulWidget {
  const _AccountSwitcherContent({
    required this.api,
    required this.currentHandle,
    required this.onSwitch,
    required this.onAddAccount,
  });

  final RasanayApi api;
  final String currentHandle;
  final SwitchAccountAction onSwitch;
  final VoidCallback onAddAccount;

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
    try {
      final values = await app.SavedAccountStore.all();
      if (mounted) {
        setState(() {
          accounts = values;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _avatar(Map<String, dynamic> account) {
    final path = (account['avatar'] ?? '').toString();
    final name = (account['name'] ?? account['handle'] ?? 'ر').toString();
    return CircleAvatar(
      radius: 20,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: path.isEmpty
          ? Text(name.isEmpty ? 'ر' : name.substring(0, 1))
          : ClipOval(
              child: Image.network(
                widget.api.imageUrl(path),
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.person_outline),
              ),
            ),
    );
  }

  Future<void> _switchAccount(String handle) async {
    if (switching != null) return;
    setState(() => switching = handle);
    try {
      await widget.onSwitch(handle);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) app.showAppSnackBar(context, error.toString());
    } finally {
      if (mounted) setState(() => switching = null);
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
              maxHeight: MediaQuery.sizeOf(context).height * .78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: app.tr('بندول'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                      const Expanded(
                        child: Center(
                          child: app.Text(
                            'د حسابونو بدلول',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Flexible(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : accounts.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(22),
                              child: app.Text('تر اوسه خوندي شوی حساب نشته.'),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                              itemCount: accounts.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 2),
                              itemBuilder: (context, index) {
                                final account = accounts[index];
                                final handle =
                                    (account['handle'] ?? '').toString();
                                final isCurrent = handle.toLowerCase() ==
                                    widget.currentHandle.toLowerCase();
                                final isSwitching = switching == handle;
                                return Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: isCurrent || switching != null
                                        ? null
                                        : () => _switchAccount(handle),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 11,
                                      ),
                                      child: Row(
                                        children: [
                                          _avatar(account),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                app.VerifiedName.fromUser(
                                                  account,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Directionality(
                                                  textDirection:
                                                      TextDirection.ltr,
                                                  child: Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    child: Text(
                                                      '@$handle',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Theme.of(context)
                                                            .hintColor,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (isCurrent)
                                            const Icon(
                                              Icons.check_circle,
                                              color: Colors.green,
                                              size: 23,
                                            )
                                          else if (isSwitching)
                                            const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.onSurface,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: switching == null ? widget.onAddAccount : null,
                      child: const app.Text('بل حساب ورزیات کړئ'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class AboutAccountPage extends StatefulWidget {
  const AboutAccountPage({
    super.key,
    required this.api,
    required this.user,
    this.calendar = 'gregorian',
  });

  final RasanayApi api;
  final Map<String, dynamic> user;
  final String calendar;

  @override
  State<AboutAccountPage> createState() => _AboutAccountPageState();
}

class _AboutAccountPageState extends State<AboutAccountPage> {
  String displayMode = 'country';
  Map<String, dynamic> settings = {};
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final supplied = (widget.user['location_display_mode'] ?? '').toString();
    if (supplied == 'region' || supplied == 'country') displayMode = supplied;
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final value = await widget.api.settings();
      if (!mounted) return;
      settings = value;
      final stored = (value['location_display_mode'] ?? displayMode).toString();
      setState(() {
        if (stored == 'region' || stored == 'country') displayMode = stored;
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _saveDisplayMode(String value) async {
    if (saving || value == displayMode) return;
    setState(() => saving = true);
    try {
      final updated = {...settings, 'location_display_mode': value};
      await widget.api.saveSettings(updated);
      if (!mounted) return;
      settings = updated;
      setState(() => displayMode = value);
      app.showAppSnackBar(context, app.tr('د ځای د ښودلو انتخاب خوندي شو.'));
    } catch (e) {
      if (mounted) app.showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final verified = user['v'] == true || user['v'] == 1 || user['v'] == '1';
    final joined = user['created'] ?? user['created_at'] ?? user['joined_at'];
    final verifiedAt = user['verified_at'];
    final country = (user['country'] ?? '').toString().trim();
    final region = (user['region'] ?? user['continent'] ?? user['location'] ?? '')
        .toString().trim();
    final location = displayMode == 'region' ? region : country;
    final locationLabel = displayMode == 'region'
        ? app.tr('سیمه / لویه وچه')
        : app.tr('هېواد');
    final changeCount = user['handle_changes'] ?? user['username_changes'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: app.Text(app.tr('د حساب په اړه'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        children: [
          const Center(child: Icon(Icons.info_outline_rounded, size: 38)),
          const SizedBox(height: 12),
          Center(
            child: app.VerifiedName.fromUser(
              user,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '@' + (user['h'] ?? '').toString(),
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _AccountInfoRow(
            icon: Icons.calendar_month_outlined,
            label: app.tr('حساب کله جوړ شوی'),
            value: app.formatCalendarDate(joined, calendar: widget.calendar),
          ),
          _AccountInfoRow(
            icon: Icons.public_outlined,
            label: locationLabel,
            value: location.isEmpty ? app.tr('معلومات نه دي ورکړل شوي') : location,
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  app.Text(app.tr('د ځای د ښودلو بڼه'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: displayMode,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: [
                      DropdownMenuItem(value: 'country', child: app.Text(app.tr('هېواد'))),
                      DropdownMenuItem(value: 'region', child: app.Text(app.tr('سیمه / لویه وچه'))),
                    ],
                    onChanged: loading || saving ? null : (value) {
                      if (value != null) _saveDisplayMode(value);
                    },
                  ),
                  if (loading || saving)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: app.Text(
                          app.tr('VPN یا Proxy د موقعیت د کره‌والي اغېزمنولای شي؛ دا معلومات اټکلي کېدای شي.'),
                          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _AccountInfoRow(
            icon: verified ? Icons.verified : Icons.verified_outlined,
            label: app.tr('د تایید حالت'),
            value: verified ? app.tr('تایید شوی') : app.tr('لا تایید شوی نه دی'),
          ),
          if (verifiedAt != null)
            _AccountInfoRow(
              icon: Icons.event_available_outlined,
              label: app.tr('د تایید نېټه'),
              value: app.formatCalendarDate(verifiedAt, calendar: widget.calendar),
            ),
          _AccountInfoRow(
            icon: Icons.edit_outlined,
            label: app.tr('د کارن نوم بدلونونه'),
            value: app.localizeDigits(changeCount.toString()),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: app.Text(app.tr('Report a problem')),
              subtitle: app.Text(app.tr('د هېواد یا سیمې د ناسم ښودلو راپور ورکړئ.')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => AccountLocationReportSheet(
                  api: widget.api,
                  initialCountry: country,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AccountLocationReportSheet extends StatefulWidget {
  const AccountLocationReportSheet({super.key, required this.api, this.initialCountry = ''});
  final RasanayApi api;
  final String initialCountry;
  @override State<AccountLocationReportSheet> createState() => _AccountLocationReportSheetState();
}

class _AccountLocationReportSheetState extends State<AccountLocationReportSheet> {
  String reason = 'wrong_country_region';
  late String countryRegion;
  final details = TextEditingController();
  bool sending = false;

  String _t(String ps, String fa, String en, String ar, String ur) {
    switch (app.AppLanguage.current) {
      case 'fa': return fa;
      case 'en': return en;
      case 'ar': return ar;
      case 'ur': return ur;
      default: return ps;
    }
  }

  List<DropdownMenuItem<String>> _regions() {
    final choices = <String, List<String>>{
      'Afghanistan': ['Afghanistan','Pakistan','Iran','India','United States','United Kingdom','Germany','Turkey','Other'],
    };
    final values = choices['Afghanistan']!;
    return values.map((v) {
      final label = switch (v) {
        'Afghanistan' => _t('افغانستان','افغانستان','Afghanistan','أفغانستان','افغانستان'),
        'Pakistan' => _t('پاکستان','پاکستان','Pakistan','باكستان','پاکستان'),
        'Iran' => _t('ایران','ایران','Iran','إيران','ایران'),
        'India' => _t('هند','هند','India','الهند','بھارت'),
        'United States' => _t('متحده ایالات','ایالات متحده','United States','الولايات المتحدة','امریکہ'),
        'United Kingdom' => _t('بریتانیا','بریتانیا','United Kingdom','المملكة المتحدة','برطانیہ'),
        'Germany' => _t('جرمني','آلمان','Germany','ألمانيا','جرمنی'),
        'Turkey' => _t('ترکیه','ترکیه','Türkiye','تركيا','ترکیہ'),
        _ => _t('نور','سایر','Other','أخرى','دیگر'),
      };
      return DropdownMenuItem(value: v, child: Text(label));
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    const allowed = ['Afghanistan','Pakistan','Iran','India','United States','United Kingdom','Germany','Turkey','Other'];
    countryRegion = allowed.contains(widget.initialCountry) ? widget.initialCountry : 'Afghanistan';
  }

  Future<void> _submit() async {
    if (sending) return;
    setState(() => sending = true);
    try {
      final response = await widget.api.submitContactRequest(
        category: 'location_accuracy',
        reason: reason,
        countryRegion: countryRegion,
        details: details.text.trim().isEmpty
            ? _t('د حساب د موقعیت د کره‌والي د بیا کتنې غوښتنه.', 'لطفاً دقت مکان حساب مرا بررسی کنید.', 'Please review the location accuracy on my account.', 'يرجى مراجعة دقة الموقع في حسابي.', 'براہ کرم میرے اکاؤنٹ کے مقام کی درستگی کا جائزہ لیں۔')
            : details.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      app.showAppSnackBar(
        context,
        _t('راپور ثبت شو. د غوښتنې شمېره: ', 'گزارش ثبت شد. شماره درخواست: ', 'Report submitted. Reference: ', 'تم إرسال البلاغ. رقم المرجع: ', 'رپورٹ جمع ہو گئی۔ حوالہ: ') +
            (response['request_id']?.toString() ?? ''),
      );
    } catch (error) {
      if (mounted) app.showAppSnackBar(context, '$error');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(18, 8, 18, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(_t('د ځای د معلوماتو راپور', 'گزارش اطلاعات مکان', 'Report a location problem', 'الإبلاغ عن مشكلة في الموقع', 'مقام کی معلومات میں مسئلہ رپورٹ کریں'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            value: 'wrong_country_region',
            groupValue: reason,
            onChanged: sending ? null : (v) => setState(() => reason = v ?? reason),
            title: Text(_t('زما هېواد/سیمه ناسمه ده', 'کشور/منطقه من اشتباه است', 'My country/region is wrong', 'بلدي/منطقتي غير صحيحة', 'میرا ملک/علاقہ غلط ہے')),
          ),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            value: 'vpn_proxy',
            groupValue: reason,
            onChanged: sending ? null : (v) => setState(() => reason = v ?? reason),
            title: Text(_t('په ناسم ډول د VPN/Proxy په توګه نښه شوی یم', 'به اشتباه به‌عنوان VPN/Proxy شناسایی شده‌ام', 'Incorrectly flagged as VPN/proxy', 'تم تصنيفي خطأً كـ VPN/Proxy', 'مجھے غلطی سے VPN/Proxy کے طور پر نشان زد کیا گیا ہے')),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: countryRegion,
            decoration: InputDecoration(labelText: _t('سم هېواد یا سیمه وټاکئ', 'کشور یا منطقه درست را انتخاب کنید', 'Select the correct country/region', 'اختر البلد/المنطقة الصحيحة', 'درست ملک/علاقہ منتخب کریں')),
            items: _regions(),
            onChanged: sending ? null : (v) { if (v != null) setState(() => countryRegion = v); },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: details,
            minLines: 2,
            maxLines: 4,
            maxLength: 1000,
            decoration: InputDecoration(
              labelText: _t('نور معلومات (اختیاري)', 'جزئیات بیشتر (اختیاری)', 'Additional details (optional)', 'تفاصيل إضافية (اختياري)', 'مزید تفصیل (اختیاری)'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: sending ? null : _submit,
            child: sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_t('راپور ولېږئ', 'ارسال گزارش', 'Submit report', 'إرسال البلاغ', 'رپورٹ جمع کریں')),
          ),
        ]),
      ),
    ),
  );
}

class _AccountInfoRow extends StatelessWidget {
  const _AccountInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 9),
        child: ListTile(
          leading: Icon(icon),
          title: app.Text(label),
          subtitle: app.Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
}
