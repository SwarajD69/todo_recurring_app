import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class EncryptionHelper {
  static const _storage = FlutterSecureStorage();
  static const _keyName = 'master_key_v1';
  static enc.Encrypter? _encrypter;

  static Future<void> init() async {
    var keyB64 = await _storage.read(key: _keyName);
    if (keyB64 == null) {
      final key = enc.Key.fromSecureRandom(32);
      keyB64 = key.base64;
      await _storage.write(key: _keyName, value: keyB64);
    }
    final key = enc.Key.fromBase64(keyB64);
    _encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
  }

  /// Format: <iv-b64>:<cipher-b64>
  static String encrypt(String plaintext) {
    if (plaintext.isEmpty || _encrypter == null) return plaintext;
    final iv = enc.IV.fromSecureRandom(16);
    final ct = _encrypter!.encrypt(plaintext, iv: iv);
    return '${iv.base64}:${ct.base64}';
  }

  static String decrypt(String stored) {
    if (stored.isEmpty || _encrypter == null) return stored;
    final parts = stored.split(':');
    if (parts.length != 2) return stored; // legacy plaintext
    try {
      return _encrypter!.decrypt64(parts[1], iv: enc.IV.fromBase64(parts[0]));
    } catch (_) {
      return stored;
    }
  }
}
