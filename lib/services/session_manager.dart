import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

class SessionManager extends ChangeNotifier {
  String? _sessionId;
  int _frameCounter = 0;
  bool _isSessionActive = false;
  DateTime? _sessionStartTime;
  
  static const _uuid = Uuid();
  
  String? get sessionId => _sessionId;
  int get frameCounter => _frameCounter;
  bool get isSessionActive => _isSessionActive;
  DateTime? get sessionStartTime => _sessionStartTime;
  
  /// Start a new session
  void startSession() {
    if (_isSessionActive) {
      debugPrint('Session already active');
      return;
    }
    
    _sessionId = _uuid.v4();
    _frameCounter = 0;
    _sessionStartTime = DateTime.now();
    _isSessionActive = true;
    
    debugPrint('Session started: $_sessionId');
    notifyListeners();
  }
  
  /// Stop the current session
  void stopSession() {
    if (!_isSessionActive) {
      debugPrint('No active session to stop');
      return;
    }
    
    _isSessionActive = false;
    debugPrint('Session stopped: $_sessionId');
    notifyListeners();
  }
  
  /// Increment frame counter
  int incrementFrameCounter() {
    if (!_isSessionActive) {
      return _frameCounter;
    }
    _frameCounter++;
    return _frameCounter;
  }
  
  /// Get current frame number
  int getCurrentFrameNumber() {
    return _frameCounter;
  }
  
  /// Reset session (clears all data)
  void reset() {
    _sessionId = null;
    _frameCounter = 0;
    _isSessionActive = false;
    _sessionStartTime = null;
    notifyListeners();
  }
}
