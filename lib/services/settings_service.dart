import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  static const String _backendUrlKey = 'backend_url';
  static const String _leftObjectOffsetKey = 'left_object_offset';
  static const String _rightObjectOffsetKey = 'right_object_offset';
  static const String _bearingSourceKey = 'bearing_source';
  
  static const String _defaultBackendUrl = 'http://192.168.10.186:8000';
  static const double _defaultLeftObjectOffset = 6.0; // meters
  static const double _defaultRightObjectOffset = 2.0; // meters
  static const String _defaultBearingSource = 'gps'; // 'gps', 'compass', 'manual'

  String _backendUrl = _defaultBackendUrl;
  double _leftObjectOffsetMeters = _defaultLeftObjectOffset;
  double _rightObjectOffsetMeters = _defaultRightObjectOffset;
  String _bearingSource = _defaultBearingSource;
  bool _isLoading = true;

  String get backendUrl => _backendUrl;
  bool get isLoading => _isLoading;
  double get leftObjectOffsetMeters => _leftObjectOffsetMeters;
  double get rightObjectOffsetMeters => _rightObjectOffsetMeters;
  String get bearingSource => _bearingSource;

  String get backendStreamUrl => '$_backendUrl/api/stream';
  String get backendHealthUrl => '$_backendUrl/api/health';

  SettingsService() {
    // Initialize with default value immediately, then load from storage
    _backendUrl = _defaultBackendUrl;
    _isLoading = false;
    // Load settings asynchronously without blocking
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_backendUrlKey);
      if (savedUrl != null && savedUrl.isNotEmpty) {
        _backendUrl = savedUrl;
      }
      
      // Load offset settings
      _leftObjectOffsetMeters = prefs.getDouble(_leftObjectOffsetKey) ?? _defaultLeftObjectOffset;
      _rightObjectOffsetMeters = prefs.getDouble(_rightObjectOffsetKey) ?? _defaultRightObjectOffset;
      _bearingSource = prefs.getString(_bearingSourceKey) ?? _defaultBearingSource;
      
      // Validate bearing source
      if (_bearingSource != 'gps' && _bearingSource != 'compass' && _bearingSource != 'manual') {
        _bearingSource = _defaultBearingSource;
      }
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      // If loading fails, keep default values
      _backendUrl = _defaultBackendUrl;
      _leftObjectOffsetMeters = _defaultLeftObjectOffset;
      _rightObjectOffsetMeters = _defaultRightObjectOffset;
      _bearingSource = _defaultBearingSource;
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
    await setLeftObjectOffset(_defaultLeftObjectOffset);
    await setRightObjectOffset(_defaultRightObjectOffset);
    await setBearingSource(_defaultBearingSource);
  }
  
  Future<bool> setBearingSource(String source) async {
    if (source != 'gps' && source != 'compass' && source != 'manual') {
      return false; // Invalid value
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bearingSourceKey, source);
      _bearingSource = source;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }
  
  Future<bool> setLeftObjectOffset(double meters) async {
    if (meters < 0 || meters > 100) {
      return false; // Validate range: 0-100 meters
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_leftObjectOffsetKey, meters);
      _leftObjectOffsetMeters = meters;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }
  
  Future<bool> setRightObjectOffset(double meters) async {
    if (meters < 0 || meters > 100) {
      return false; // Validate range: 0-100 meters
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_rightObjectOffsetKey, meters);
      _rightObjectOffsetMeters = meters;
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }
}

