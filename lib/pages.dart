import 'package:flutter/material.dart';
import 'actions.dart';
import 'state.dart';
import 'ui.dart';

// ───────────────────────── PIN screen ─────────────────────────
class PinScreen extends StatefulWidget {
  final bool setup;
  final VoidCallback? onDone;
  const PinScreen({super.key, required this.setup, this.onDone});
  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  String pin = '';
  String? first, err;

  @override
  void initState() {
    super.initState();
    if (!widget.setup) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final s = Scope.read(context);
        if (s.bio && await s.bioAvailable() && await s.bioAuth()) s.unlock();
      });
    }
  }

  void _tap(String d) {
    if (pin.length >= 6) return;
    setState(() { pin += d; err = null; });
    if (pin.length == 6) _done();
  }

  Future<void> _done() async {
    final s = Scope.read(context);
    if (widget.setup) {
      if (first == null) {
        setState(() { first = pin; pin = ''; });
      } else if (first == pin) {
        await s.setPin(pin);
        if (widget.onDone != null) { widget.onDone!(); } else { s.unlock(); }
      } else {
        setState(() { err = s.t('pin_mismatch'); pin = ''; first = null; });
      }
    } else {
      if (await s.checkPin(pin)) {
        s.unlock();
      } else {
        setState(() { err = s.t('pin_wrong'); pin = ''; });
      }
    }
  }

  Widget _key(Widget child, VoidCallback? on) => Padding(
        padding: const EdgeInsets.all(7),
        child: SizedBox(
          width: 74,
          height: 74,
          child: on == null ? const SizedBox() : Glass(radius: 37, padding: EdgeInsets.zero, onTap: on, child: Center(child: child)),
        ),
      );

  Widget _num(String d) => _key(Text(d, style: const TextStyle(fontSize: 26)), () => _tap(d));

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final p = palOf(context);
    final title = widget.setup ? (first == null ? s.t('set_pin') : s.t('confirm_pin')) : s.t('enter_pin');
    return AppBg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [p.a, p.b]),
                  ),
                  child: const Icon(Icons.lock_rounded, size: 38, color: Color(0xFF14111F)),
                ),
                const SizedBox(height: 18),
                const Text('FlashLock', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(title, style: TextStyle(color: Colors.white.withAlpha(180))),
                const SizedBox(height: 22),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 6; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < pin.length ? p.a : Colors.white.withAlpha(30),
                      ),
                    ),
                ]),
                SizedBox(
                  height: 36,
                  child: Center(child: Text(err ?? '', style: const TextStyle(color: Colors.redAccent))),
                ),
                for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
                  Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row) _num(d)]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _key(
                    const Icon(Icons.fingerprint, size: 30),
                    (!widget.setup && s.bio)
                        ? () async { if (await s.bioAuth()) s.unlock(); }
                        : null,
                  ),
                  _num('0'),
                  _key(const Icon(Icons.backspace_outlined),
                      () => setState(() { if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1); })),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Shell with capsule nav ─────────────────────────
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  void _addSheet() {
    final s = Scope.read(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sc) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Glass(
            onTap: () { Navigator.pop(sc); lockFlow(context); },
            child: ListTile(
              leading: const Icon(Icons.lock_rounded),
              title: Text(s.t('lock_file')),
              subtitle: Text(s.t('lock_sub')),
            ),
          ),
          const SizedBox(height: 12),
          Glass(
            onTap: () { Navigator.pop(sc); unlockFlow(context); },
            child: ListTile(
              leading: const Icon(Icons.lock_open_rounded),
              title: Text(s.t('unlock_file')),
              subtitle: Text(s.t('unlock_sub')),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _item(int i, IconData icon, String label) {
    final p = palOf(context);
    final sel = tab == i;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => setState(() => tab = i),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: sel ? p.a : Colors.white60),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: sel ? p.a : Colors.white60)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final p = palOf(context);
    final pages = [
      HomePage(onGo: (i) => setState(() => tab = i)),
      const VaultPage(),
      const SettingsPage(),
    ];
    final pageIdx = tab; // 0 home, 1 vault, 2 settings
    return AppBg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (w, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
              child: w,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(pageIdx), child: pages[pageIdx]),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
            child: Glass(
              radius: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                height: 66,
                child: Row(children: [
                  _item(0, Icons.home_rounded, s.t('home')),
                  _item(1, Icons.shield_rounded, s.t('vault')),
                  GestureDetector(
                    onTap: _addSheet,
                    child: Container(
                      width: 52,
                      height: 52,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [p.a, p.b]),
                        boxShadow: [BoxShadow(color: p.a.withAlpha(90), blurRadius: 16)],
                      ),
                      child: const Icon(Icons.add_rounded, color: Color(0xFF14111F), size: 30),
                    ),
                  ),
                  _item(2, Icons.settings_rounded, s.t('settings')),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Home ─────────────────────────
class HomePage extends StatefulWidget {
  final void Function(int) onGo;
  const HomePage({super.key, required this.onGo});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Scope.read(context).loadVols());
  }

  void _driveSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _DriveSheet(),
    );
  }

  void _uiSheet() {
    final s = Scope.read(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Glass(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('theme'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 12),
            const PaletteGrid(),
          ]),
        ),
      ),
    );
  }

  Widget _tile(IconData i, String label, VoidCallback on) => Expanded(
        child: Glass(
          onTap: on,
          child: Column(children: [
            Icon(i, size: 30, color: palOf(context).a),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final p = palOf(context);
    final v = s.vols.isNotEmpty ? s.vols.first : null;

    Widget drive;
    if (v == null) {
      drive = Glass(
        child: Row(children: [
          const Icon(Icons.usb_off_rounded, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('no_drive'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(s.t('no_drive_hint'), style: TextStyle(fontSize: 12, color: Colors.white.withAlpha(150))),
            ]),
          ),
          s.volsLoading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : IconButton(onPressed: s.loadVols, icon: const Icon(Icons.refresh_rounded)),
        ]),
      );
    } else {
      final total = (v['total'] as num).toInt();
      final free = (v['free'] as num).toInt();
      final frac = total > 0 ? (total - free) / total : 0.0;
      drive = Glass(
        onTap: _driveSheet,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.usb_rounded, color: p.a),
            const SizedBox(width: 10),
            Expanded(child: Text('${v['label']}', style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(fmt(free), style: TextStyle(color: p.b, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: frac),
              duration: const Duration(milliseconds: 600),
              builder: (_, val, __) => LinearProgressIndicator(
                value: val,
                minHeight: 10,
                backgroundColor: Colors.white.withAlpha(30),
                valueColor: AlwaysStoppedAnimation(p.a),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(s.t('free_of', {'f': fmt(free), 't': fmt(total)}), style: const TextStyle(fontSize: 13)),
            Text(s.t('tap_details'), style: TextStyle(fontSize: 11, color: Colors.white.withAlpha(130))),
          ]),
        ]),
      );
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
        children: [
          Row(children: [
            Icon(Icons.lock_rounded, color: p.a),
            const SizedBox(width: 8),
            const Text('FlashLock', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 16),
          drive,
          const SizedBox(height: 14),
          Row(children: [
            _tile(Icons.tune_rounded, s.t('app_settings'), () => widget.onGo(2)),
            const SizedBox(width: 12),
            _tile(Icons.palette_rounded, s.t('ui_settings'), _uiSheet),
          ]),
          const SizedBox(height: 22),
          Text(s.t('recent'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 10),
          if (s.recs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(s.t('empty_vault'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withAlpha(140))),
            )
          else
            for (final r in s.recs.take(3)) _RecTile(r: r),
        ],
      ),
    );
  }
}

class _DriveSheet extends StatelessWidget {
  const _DriveSheet();
  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(k, style: TextStyle(color: Colors.white.withAlpha(160))),
            Flexible(child: Text(v, textAlign: TextAlign.end)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Glass(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.t('details'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
            IconButton(onPressed: s.loadVols, icon: const Icon(Icons.refresh_rounded)),
          ]),
          if (s.vols.isEmpty) Text(s.t('no_drive')),
          for (final v in s.vols) ...[
            const Divider(),
            Text('${v['label']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            row(s.t('total'), fmt(v['total'] as num)),
            row(s.t('used'), fmt((v['total'] as num) - (v['free'] as num))),
            row(s.t('free'), fmt(v['free'] as num)),
            row('Path', '${v['path']}'),
          ],
        ]),
      ),
    );
  }
}

class _RecTile extends StatelessWidget {
  final Rec r;
  final VoidCallback? onDelete;
  const _RecTile({required this.r, this.onDelete});
  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final p = palOf(context);
    final d = DateTime.fromMillisecondsSinceEpoch(r.ts);
    final date = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    final lock = r.kind == 'lock';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Icon(lock ? Icons.lock_rounded : Icons.lock_open_rounded, color: lock ? p.a : p.b),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${s.t(lock ? 'rec_lock' : 'rec_unlock')} · $date · ${fmt(r.size)}',
                  style: TextStyle(fontSize: 12, color: Colors.white.withAlpha(150))),
            ]),
          ),
          if (onDelete != null) IconButton(onPressed: onDelete, icon: const Icon(Icons.close_rounded, size: 20)),
        ]),
      ),
    );
  }
}

// ───────────────────────── Vault ─────────────────────────
class VaultPage extends StatefulWidget {
  const VaultPage({super.key});
  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Scope.read(context).loadFiles());
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final p = palOf(context);
    Widget body;
    if (s.tree == null) {
      body = Glass(
        child: SizedBox(
          width: double.infinity,
          child: Column(children: [
            Icon(Icons.folder_open_rounded, size: 46, color: p.a),
            const SizedBox(height: 12),
            Text(s.t('vault_pick'), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: s.pickTree,
              icon: const Icon(Icons.folder_rounded),
              label: Text(s.t('vault_pick_btn')),
            ),
          ]),
        ),
      );
    } else if (s.filesLoading) {
      body = const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()));
    } else if (s.treeError) {
      body = Glass(child: Text(s.t('vault_err')));
    } else if (s.files.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Text(s.t('vault_empty_folder'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withAlpha(140))),
      );
    } else {
      body = Column(children: [
        for (final f in s.files)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              onTap: () => openFlow(context, f),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(Icons.lock_rounded, color: p.a),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      (f['name'] as String).replaceAll(RegExp(r'\.flk$', caseSensitive: false), ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(_sub(f), style: TextStyle(fontSize: 12, color: Colors.white.withAlpha(150))),
                  ]),
                ),
                Icon(Icons.play_circle_outline_rounded, color: p.b),
              ]),
            ),
          ),
      ]);
    }
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
        children: [
          Row(children: [
            Expanded(child: Text(s.t('vault'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
            if (s.tree != null) IconButton(onPressed: s.loadFiles, tooltip: s.t('refresh'), icon: const Icon(Icons.refresh_rounded)),
            if (s.tree != null) IconButton(onPressed: s.pickTree, tooltip: s.t('vault_pick_btn'), icon: const Icon(Icons.folder_rounded)),
          ]),
          const SizedBox(height: 14),
          body,
          const SizedBox(height: 16),
          Text(s.t('temp_note'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.white.withAlpha(120))),
        ],
      ),
    );
  }

  String _sub(Map<String, dynamic> f) {
    final size = fmt((f['size'] as num).toInt());
    final m = (f['modified'] as num).toInt();
    if (m <= 0) return size;
    final d = DateTime.fromMillisecondsSinceEpoch(m);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} · $size';
  }
}

// ───────────────────────── Settings ─────────────────────────
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _toggleBio(BuildContext c, bool v) async {
    final s = Scope.read(c);
    if (!v) return s.setBio(false);
    if (!await s.bioAvailable()) {
      if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s.t('bio_unavail'))));
      return;
    }
    if (await s.bioAuth()) s.setBio(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    Widget head(String t) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
        children: [
          Text(s.t('settings'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          head(s.t('language')),
          Glass(
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'th', label: Text('ไทย')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {s.lang},
                onSelectionChanged: (v) => s.setLang(v.first),
              ),
            ),
          ),
          head(s.t('theme')),
          const Glass(child: PaletteGrid()),
          head(s.t('security')),
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            child: Column(children: [
              SwitchListTile(
                value: s.bio,
                onChanged: (v) => _toggleBio(context, v),
                title: Text(s.t('bio')),
                secondary: const Icon(Icons.fingerprint),
              ),
              SwitchListTile(
                value: s.secure,
                onChanged: s.setSecure,
                title: Text(s.t('secure')),
                subtitle: Text(s.t('secure_desc')),
                secondary: const Icon(Icons.visibility_off_rounded),
              ),
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: Text(s.t('change_pin')),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (c) => PinScreen(setup: true, onDone: () => Navigator.of(c).pop()),
                )),
              ),
              ListTile(
                leading: const Icon(Icons.key_rounded),
                title: Text(s.t('master')),
                subtitle: Text(s.t('master_desc')),
                trailing: Text(s.hasMaster ? 'ON' : 'OFF'),
                onTap: () async {
                  final pw = await askPw(context, title: s.t(s.hasMaster ? 'master_change' : 'master_set'), confirm: true);
                  if (pw != null) await s.setMaster(pw);
                },
              ),
              if (s.hasMaster)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded),
                  title: Text(s.t('master_remove')),
                  onTap: () => s.setMaster(null),
                ),
            ]),
          ),
          head(s.t('about')),
          Glass(child: Text(s.t('about_text'))),
        ],
      ),
    );
  }
}
