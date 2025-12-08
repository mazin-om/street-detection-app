import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  static const String _backendUrlKey = 'backend_url';
  static const String _defaultBackendUrl = 'http://192.168.10.144:8000';

  String _backendUrl = _defaultBackendUrl;
  bool _isLoading = true;

  String get backendUrl => _backendUrl;
  bool get isLoading => _isLoading;

  String get backendStreamUrl => '$_backendUrl/api/stream';
  String get backendHealthUrl => '$_backendUrl/api/health';

  SettingsService() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _backendUrl = prefs.getString(_backendUrlKey) ?? _defaultBackendUrl;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _backendUrl = _defaultBackendUrl;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> setBackendUrl(String url) async {
    // Validate URL format
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return false;
    }

    // Remove trailing slash and /api paths
    url = url.replaceAll(RegExp(r'/?api.*$'), '').replaceAll(RegExp(r'/$'), '');

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_backendUrlKey, url);
      _backendUrl = url;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> resetToDefault() async {
    await setBackendUrl(_defaultBackendUrl);
  }
}

