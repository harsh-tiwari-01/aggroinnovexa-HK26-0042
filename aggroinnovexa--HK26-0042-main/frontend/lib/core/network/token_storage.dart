import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists authentication tokens and user configuration securely.
class TokenStorage {
  static const _accessKey = 'textnexa_access_token';
  static const _refreshKey = 'textnexa_refresh_token';
  static const _baseUrlKey = 'textnexa_base_url';

  final FlutterSecureStorage _secureStorage;

  TokenStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  Future<void> saveTokens(String accessToken, String refreshToken) async {
    try {
      await _secureStorage.write(key: _accessKey, value: accessToken);
      await _secureStorage.write(key: _refreshKey, value: refreshToken);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, accessToken);
      await prefs.setString(_refreshKey, refreshToken);
    }
  }

  Future<(String?, String?)> readTokens() async {
    try {
      final access = await _secureStorage.read(key: _accessKey);
      final refresh = await _secureStorage.read(key: _refreshKey);
      if (access != null || refresh != null) {
        return (access, refresh);
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_accessKey), prefs.getString(_refreshKey));
  }

  Future<void> clearTokens() async {
    try {
      await _secureStorage.delete(key: _accessKey);
      await _secureStorage.delete(key: _refreshKey);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
  }

  Future<void> saveBaseUrl(String baseUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, baseUrl);
  }

  Future<String?> readBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_baseUrlKey);
  }
}
