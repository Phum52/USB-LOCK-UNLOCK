import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'crypto.dart';
import 'state.dart';
import 'ui.dart';

Future<String?> askPw(BuildContext c, {required String title, bool confirm = false}) =>
    showDialog<String>(context: c, builder: (_) => _PwDialog(title: title, confirm: confirm));

class _PwDialog extends StatefulWidget {
  final String title;
  final bool confirm;
  const _PwDialog({required this.title, required this.confirm});
  @override
  State<_PwDialog> createState() => _PwDialogState();
}

class _PwDialogState extends State<_PwDialog> {
  final a = TextEditingController(), b = TextEditingController();
  bool hide = true;
  String? err;

  @override
  void dispose() { a.dispose(); b.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    return AlertDialog(
      backgroundColor: const Color(0xFF1B1830),
      title: Text(widget.title),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: a,
          obscureText: hide,
          decoration: InputDecoration(
            labelText: s.t('password'),
            suffixIcon: IconButton(
              icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => hide = !hide),
            ),
          ),
        ),
        if (widget.confirm)
          TextField(controller: b, obscureText: hide, decoration: InputDecoration(labelText: s.t('confirm_pw'))),
        if (err != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(err!, style: const TextStyle(color: Colors.redAccent)),
          ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: () {
            if (widget.confirm) {
              if (a.text.length < 6) return setState(() => err = s.t('pw_short'));
              if (a.text != b.text) return setState(() => err = s.t('pw_mismatch'));
            } else if (a.text.isEmpty) {
              return;
            }
            Navigator.pop(context, a.text);
          },
          child: Text(s.t('ok')),
        ),
      ],
    );
  }
}

void _progress(BuildContext c, String text) {
  showDialog(
    context: c,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Glass(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 16),
            Text(text, style: const TextStyle(decoration: TextDecoration.none, fontSize: 15, fontWeight: FontWeight.normal)),
          ]),
        ),
      ),
    ),
  );
}

void _snack(BuildContext c, String msg) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

Future<FilePickerResult?> _pick(AppState s) async {
  s.busy = true;
  try {
    return await FilePicker.platform.pickFiles(withData: true);
  } finally {
    s.busy = false;
  }
}

Future<String?> _save(AppState s, String name, Uint8List bytes) async {
  s.busy = true;
  try {
    return await FilePicker.platform.saveFile(dialogTitle: s.t('pick_hint'), fileName: name, bytes: bytes);
  } finally {
    s.busy = false;
  }
}

Future<Map<String, dynamic>?> _decryptInteractive(BuildContext c, AppState s, Uint8List data) async {
  if (s.hasMaster) {
    final m = await s.master();
    if (m != null) {
      _progress(c, s.t('decrypting'));
      final x = await compute(decIso, {'data': data, 'pw': m});
      if (!c.mounted) return null;
      Navigator.of(c, rootNavigator: true).pop();
      if (x['err'] == 'format') { _snack(c, s.t('not_flk')); return null; }
      if (x['err'] == null) return x;
    }
  }
  while (true) {
    if (!c.mounted) return null;
    final pw = await askPw(c, title: s.t('unlock_file'));
    if (pw == null || !c.mounted) return null;
    _progress(c, s.t('decrypting'));
    final x = await compute(decIso, {'data': data, 'pw': pw});
    if (!c.mounted) return null;
    Navigator.of(c, rootNavigator: true).pop();
    if (x['err'] == 'format') { _snack(c, s.t('not_flk')); return null; }
    if (x['err'] == 'auth') { _snack(c, s.t('wrong_pw')); continue; }
    return x;
  }
}

Future<void> lockFlow(BuildContext c) async {
  final s = Scope.read(c);
  final r = await _pick(s);
  if (r == null || r.files.isEmpty) return;
  final f = r.files.first;
  final data = f.bytes;
  if (data == null) { if (c.mounted) _snack(c, s.t('no_data')); return; }
  if (!c.mounted) return;

  String? pw;
  if (s.hasMaster) {
    final ch = await showDialog<String>(
      context: c,
      builder: (_) => SimpleDialog(
        backgroundColor: const Color(0xFF1B1830),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(c, 'master'), child: Text(s.t('use_master'))),
          SimpleDialogOption(onPressed: () => Navigator.pop(c, 'custom'), child: Text(s.t('use_custom'))),
        ],
      ),
    );
    if (ch == null) return;
    if (ch == 'master') {
      pw = await s.master();
    } else {
      if (!c.mounted) return;
      pw = await askPw(c, title: s.t('use_custom'), confirm: true);
    }
  } else {
    pw = await askPw(c, title: s.t('lock_file'), confirm: true);
  }
  if (pw == null || !c.mounted) return;

  _progress(c, s.t('encrypting'));
  final out = await compute(encIso, {'name': f.name, 'data': data, 'pw': pw});
  if (!c.mounted) return;
  Navigator.of(c, rootNavigator: true).pop();
  if (out['err'] != null) { _snack(c, s.t('no_data')); return; }

  final bytes = out['data'] as Uint8List;
  String? saved;
  if (s.tree != null) saved = await s.createDoc('${f.name}.flk', bytes);
  saved ??= await _save(s, '${f.name}.flk', bytes);
  if (!c.mounted) return;
  if (saved == null) { _snack(c, s.t('cancelled')); return; }
  s.addRec(Rec(f.name, 'lock', data.length, DateTime.now().millisecondsSinceEpoch));
  if (s.tree != null) s.loadFiles();
  _snack(c, '${s.t('saved')} · ${s.t('orig_hint')}');
}

Future<void> unlockFlow(BuildContext c) async {
  final s = Scope.read(c);
  final r = await _pick(s);
  if (r == null || r.files.isEmpty) return;
  final data = r.files.first.bytes;
  if (data == null) { if (c.mounted) _snack(c, s.t('no_data')); return; }
  if (!c.mounted) return;

  final res = await _decryptInteractive(c, s, data);
  if (res == null || !c.mounted) return;
  final name = res['name'] as String;
  final bytes = res['data'] as Uint8List;
  final saved = await _save(s, name, bytes);
  if (!c.mounted) return;
  if (saved == null) { _snack(c, s.t('cancelled')); return; }
  s.addRec(Rec(name, 'unlock', bytes.length, DateTime.now().millisecondsSinceEpoch));
  _snack(c, s.t('saved'));
}

/// Open a .flk file from the vault: decrypt to a temp file and hand it to the phone's own app.
Future<void> openFlow(BuildContext c, Map<String, dynamic> f) async {
  final s = Scope.read(c);
  _progress(c, s.t('opening'));
  final data = await s.readDoc(f['uri'] as String);
  if (!c.mounted) return;
  Navigator.of(c, rootNavigator: true).pop();
  if (data == null) { _snack(c, s.t('no_data')); return; }

  final res = await _decryptInteractive(c, s, data);
  if (res == null || !c.mounted) return;

  final name = (res['name'] as String).replaceAll(RegExp(r'[\\/]'), '_');
  final dir = Directory('${(await getTemporaryDirectory()).path}/flk_open');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(res['data'] as Uint8List, flush: true);

  s.busy = true; // don't auto-lock while the viewer app is in front
  Future.delayed(const Duration(seconds: 5), () => s.busy = false);
  final o = await OpenFilex.open(file.path);
  if (o.type != ResultType.done) {
    s.busy = false;
    if (c.mounted) _snack(c, s.t('no_viewer'));
  }
}
