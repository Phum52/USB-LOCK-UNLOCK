import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'strings.dart';

class Rec {
  final String name, kind; // kind: lock | unlock
  final int size, ts;
  Rec(this.name, this.kind, this.size, this.ts);
  Map<String, dynamic> toJson() => {'n': name, 'k': kind, 's': size, 't': ts};
  factory Rec.fromJson(Map<String, dynamic> j) => Rec(j['n'], j['k'], j['s'], j['t']);
}

class AppState extends ChangeNotifier {
  late SharedPreferences _p;
  final _sec = const FlutterSecureStorage();
  static const _ch = MethodChannel('flashlock/storage');

  bool loaded = false, unlocked = false, busy = false, bio = false, hasMaster = false, volsLoading = false;
  String? pinHash;
  int palette = 0;
  String lang = 'th';
  List<Rec> recs = [];
  List<Map<String, dynamic>> vols = [];
  String? tree;
  bool secure = true, filesLoading = false, treeError = false;
  List<Map<String, dynamic>> files = [];

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    palette = _p.getInt('pal') ?? 0;
    lang = _p.getString('lang') ?? 'th';
    bio = _p.getBool('bio') ?? false;
    tree = _p.getString('tree');
    secure = _p.getBool('secure') ?? true;
    recs = (_p.getStringList('recs') ?? [])
        .map((e) => Rec.fromJson(jsonDecode(e) as Map<String, dynamic>))
        .toList();
    try {
      pinHash = await _sec.read(key: 'pin');
      hasMaster = (await _sec.read(key: 'master')) != null;
    } catch (_) {}
    _applySecure();
    wipeTemp();
    loaded = true;
    notifyListeners();
  }

  String t(String k, [Map<String, String>? a]) {
    var s = kStr[lang]?[k] ?? k;
    a?.forEach((key, v) => s = s.replaceAll('{$key}', v));
    return s;
  }

  void setPalette(int i) { palette = i; _p.setInt('pal', i); notifyListeners(); }
  void setLang(String l) { lang = l; _p.setString('lang', l); notifyListeners(); }
  void setBio(bool v) { bio = v; _p.setBool('bio', v); notifyListeners(); }
  void unlock() { unlocked = true; notifyListeners(); }
  void lock() { unlocked = false; wipeTemp(); notifyListeners(); }

  Future<String> _hash(String pin) async {
    final h = await Sha256().hash(utf8.encode('flk-v1:$pin'));
    return base64.encode(h.bytes);
  }

  Future<void> setPin(String pin) async {
    pinHash = await _hash(pin);
    await _sec.write(key: 'pin', value: pinHash);
    notifyListeners();
  }

  Future<bool> checkPin(String pin) async => (await _hash(pin)) == pinHash;

  Future<bool> bioAvailable() async {
    try {
      final a = LocalAuthentication();
      return await a.isDeviceSupported() && await a.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<bool> bioAuth() async {
    busy = true;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: t('bio_reason'),
        options: const AuthenticationOptions(biometricOnly: true),
      );
    } catch (_) {
      return false;
    } finally {
      busy = false;
    }
  }

  Future<String?> master() => _sec.read(key: 'master');
  Future<void> setMaster(String? pw) async {
    if (pw == null) {
      await _sec.delete(key: 'master');
    } else {
      await _sec.write(key: 'master', value: pw);
    }
    hasMaster = pw != null;
    notifyListeners();
  }

  void addRec(Rec r) {
    recs.insert(0, r);
    if (recs.length > 200) recs = recs.sublist(0, 200);
    _saveRecs();
  }

  void delRec(int i) { recs.removeAt(i); _saveRecs(); }

  void _saveRecs() {
    _p.setStringList('recs', recs.map((e) => jsonEncode(e.toJson())).toList());
    notifyListeners();
  }

  Future<void> loadVols() async {
    volsLoading = true;
    notifyListeners();
    try {
      final r = await _ch.invokeMethod<List<dynamic>>('volumes');
      vols = (r ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      vols = [];
    }
    volsLoading = false;
    notifyListeners();
  }

  // ── folder on the flash drive (SAF) ──
  Future<bool> pickTree() async {
    busy = true;
    try {
      final r = await _ch.invokeMethod<String>('pickTree');
      if (r != null) {
        tree = r;
        await _p.setString('tree', r);
        notifyListeners();
        await loadFiles();
        return true;
      }
    } catch (_) {
    } finally {
      busy = false;
    }
    return false;
  }

  Future<void> loadFiles() async {
    if (tree == null) return;
    filesLoading = true;
    notifyListeners();
    try {
      final r = await _ch.invokeMethod<List<dynamic>>('list', {'tree': tree});
      files = (r ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        ..sort((a, b) => (b['modified'] as num).compareTo(a['modified'] as num));
      treeError = false;
    } catch (_) {
      files = [];
      treeError = true;
    }
    filesLoading = false;
    notifyListeners();
  }

  Future<Uint8List?> readDoc(String uri) async {
    try {
      return await _ch.invokeMethod<Uint8List>('read', {'uri': uri});
    } catch (_) {
      return null;
    }
  }

  Future<String?> createDoc(String name, Uint8List bytes) async {
    try {
      return await _ch.invokeMethod<String>('create', {'tree': tree, 'name': name, 'bytes': bytes});
    } catch (_) {
      return null;
    }
  }

  // ── screenshot block ──
  void _applySecure() {
    _ch.invokeMethod('setSecure', {'on': secure}).catchError((_) {});
  }

  void setSecure(bool v) {
    secure = v;
    _p.setBool('secure', v);
    _applySecure();
    notifyListeners();
  }

  // ── temp files used for opening ──
  Future<void> wipeTemp() async {
    try {
      final d = Directory('${(await getTemporaryDirectory()).path}/flk_open');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }
}
