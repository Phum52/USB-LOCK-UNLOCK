import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

const _magic = [0x46, 0x4C, 0x4B, 0x31]; // "FLK1"
const _iters = 120000;

Future<SecretKey> _key(String pw, List<int> salt) {
  final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: _iters, bits: 256);
  return kdf.deriveKeyFromPassword(password: pw, nonce: salt);
}

/// args: name (String), data (Uint8List), pw (String)
Future<Map<String, dynamic>> encIso(Map<String, dynamic> a) async {
  try {
    final name = utf8.encode(a['name'] as String);
    final data = a['data'] as Uint8List;
    final plain = BytesBuilder()
      ..add([name.length >> 8, name.length & 255])
      ..add(name)
      ..add(data);
    final algo = AesGcm.with256bits();
    final salt = SecretKeyData.random(length: 16).bytes;
    final nonce = algo.newNonce();
    final key = await _key(a['pw'] as String, salt);
    final box = await algo.encrypt(plain.toBytes(), secretKey: key, nonce: nonce);
    final out = BytesBuilder()
      ..add(_magic)
      ..add(salt)
      ..add(nonce)
      ..add(box.cipherText)
      ..add(box.mac.bytes);
    return {'data': out.toBytes()};
  } catch (_) {
    return {'err': 'fail'};
  }
}

/// args: data (Uint8List), pw (String)
Future<Map<String, dynamic>> decIso(Map<String, dynamic> a) async {
  try {
    final b = a['data'] as Uint8List;
    if (b.length < 32 + 16 + 2 ||
        b[0] != _magic[0] || b[1] != _magic[1] || b[2] != _magic[2] || b[3] != _magic[3]) {
      return {'err': 'format'};
    }
    final salt = b.sublist(4, 20);
    final nonce = b.sublist(20, 32);
    final cipher = b.sublist(32, b.length - 16);
    final mac = b.sublist(b.length - 16);
    final key = await _key(a['pw'] as String, salt);
    final plain = await AesGcm.with256bits()
        .decrypt(SecretBox(cipher, nonce: nonce, mac: Mac(mac)), secretKey: key);
    final p = Uint8List.fromList(plain);
    final n = (p[0] << 8) | p[1];
    final name = utf8.decode(p.sublist(2, 2 + n));
    return {'name': name, 'data': Uint8List.fromList(p.sublist(2 + n))};
  } on SecretBoxAuthenticationError {
    return {'err': 'auth'};
  } catch (_) {
    return {'err': 'format'};
  }
}
