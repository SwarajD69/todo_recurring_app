import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PinHelper {
  static const _keyHash = 'pin_hash';
  static const _keyEnabled = 'pin_enabled';
  static const _salt = 'todo_app_salt_v1';

  static String _hash(String pin) =>
      sha256.convert(utf8.encode(pin + _salt)).toString();

  static Future<bool> isEnabled() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getBool(_keyEnabled) ?? false;
  }

  static Future<void> setPin(String pin) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_keyHash, _hash(pin));
    await sp.setBool(_keyEnabled, true);
  }

  static Future<bool> verify(String pin) async {
    final sp = await SharedPreferences.getInstance();
    final stored = sp.getString(_keyHash);
    if (stored == null) return false;
    return stored == _hash(pin);
  }

  static Future<void> disable() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_keyHash);
    await sp.setBool(_keyEnabled, false);
  }
}
