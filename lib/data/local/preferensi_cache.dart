import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Cache preferensi per user untuk dipakai saat offline.
/// Data dihapus saat logout lewat clearUser().
class PreferensiCache {
  static String _key(String userId) => 'preferensi_cache_$userId';

  static Future<void> simpan(String userId, Map<String, dynamic> json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), jsonEncode(json));
  }

  static Future<Map<String, dynamic>?> baca(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> clearUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(userId));
  }
}