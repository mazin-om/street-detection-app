import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Session metadata and statistics
class SessionInfo {
  final String sessionId;
  final DateTime startTime;
  final DateTime? endTime;
  final int framesAnalyzed;
  final int framesSent;
  final int detectionsReceived;
  final int detectionsSaved;
  final int duplicatesFiltered;
  final String? filePath; // Path to saved JSON file
  final bool isActive;

  SessionInfo({
    required this.sessionId,
    required this.startTime,
    this.endTime,
    this.framesAnalyzed = 0,
    this.framesSent = 0,
    this.detectionsReceived = 0,
    this.detectionsSaved = 0,
    this.duplicatesFiltered = 0,
    this.filePath,
    this.isActive = false,
  });

  Duration get duration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  String get durationString {
    final d = duration;
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes % 60}m ${d.inSeconds % 60}s';
    } else if (d.inMinutes > 0) {
      return '${d.inMinutes}m ${d.inSeconds % 60}s';
    } else {
      return '${d.inSeconds}s';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'session_id': sessionId,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
      'duration_seconds': duration.inSeconds,
      'frames_analyzed': framesAnalyzed,
      'frames_sent': framesSent,
      'detections_received': detectionsReceived,
      'detections_saved': detectionsSaved,
      'duplicates_filtered': duplicatesFiltered,
      'file_path': filePath,
      'is_active': isActive,
    };
  }

  factory SessionInfo.fromJson(Map<String, dynamic> json) {
    return SessionInfo(
      sessionId: json['session_id'] as String,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: json['end_time'] != null ? DateTime.parse(json['end_time'] as String) : null,
      framesAnalyzed: json['frames_analyzed'] as int? ?? 0,
      framesSent: json['frames_sent'] as int? ?? 0,
      detectionsReceived: json['detections_received'] as int? ?? 0,
      detectionsSaved: json['detections_saved'] as int? ?? 0,
      duplicatesFiltered: json['duplicates_filtered'] as int? ?? 0,
      filePath: json['file_path'] as String?,
      isActive: json['is_active'] as bool? ?? false,
    );
  }
}

class SessionsService extends ChangeNotifier {
  final List<SessionInfo> _sessions = [];
  static const String _sessionsFileName = 'sessions_history.json';

  List<SessionInfo> get sessions => List.unmodifiable(_sessions);
  int get totalSessions => _sessions.length;
  int get activeSessions => _sessions.where((s) => s.isActive).length;

  SessionsService() {
    _loadSessions();
  }

  /// Add or update a session
  void addOrUpdateSession(SessionInfo session) {
    final index = _sessions.indexWhere((s) => s.sessionId == session.sessionId);
    if (index >= 0) {
      _sessions[index] = session;
    } else {
      _sessions.insert(0, session); // Add to beginning (newest first)
    }
    _saveSessions();
    notifyListeners();
  }

  /// Update session statistics
  void updateSessionStats({
    required String sessionId,
    int? framesAnalyzed,
    int? framesSent,
    int? detectionsReceived,
    int? detectionsSaved,
    int? duplicatesFiltered,
  }) {
    final index = _sessions.indexWhere((s) => s.sessionId == sessionId);
    if (index >= 0) {
      final session = _sessions[index];
      _sessions[index] = SessionInfo(
        sessionId: session.sessionId,
        startTime: session.startTime,
        endTime: session.endTime,
        framesAnalyzed: framesAnalyzed ?? session.framesAnalyzed,
        framesSent: framesSent ?? session.framesSent,
        detectionsReceived: detectionsReceived ?? session.detectionsReceived,
        detectionsSaved: detectionsSaved ?? session.detectionsSaved,
        duplicatesFiltered: duplicatesFiltered ?? session.duplicatesFiltered,
        filePath: session.filePath,
        isActive: session.isActive,
      );
      _saveSessions();
      notifyListeners();
    }
  }

  /// Mark session as ended
  void endSession(String sessionId, {String? filePath}) {
    final index = _sessions.indexWhere((s) => s.sessionId == sessionId);
    if (index >= 0) {
      final session = _sessions[index];
      _sessions[index] = SessionInfo(
        sessionId: session.sessionId,
        startTime: session.startTime,
        endTime: DateTime.now(),
        framesAnalyzed: session.framesAnalyzed,
        framesSent: session.framesSent,
        detectionsReceived: session.detectionsReceived,
        detectionsSaved: session.detectionsSaved,
        duplicatesFiltered: session.duplicatesFiltered,
        filePath: filePath ?? session.filePath,
        isActive: false,
      );
      _saveSessions();
      notifyListeners();
    }
  }

  /// Get session by ID
  SessionInfo? getSession(String sessionId) {
    try {
      return _sessions.firstWhere((s) => s.sessionId == sessionId);
    } catch (e) {
      return null;
    }
  }

  /// Load sessions from file
  Future<void> _loadSessions() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$_sessionsFileName');
      
      if (await file.exists()) {
        final content = await file.readAsString();
        final List<dynamic> jsonList = jsonDecode(content);
        _sessions.clear();
        _sessions.addAll(
          jsonList.map((json) => SessionInfo.fromJson(json as Map<String, dynamic>)),
        );
        // Sort by start time (newest first)
        _sessions.sort((a, b) => b.startTime.compareTo(a.startTime));
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading sessions: $e');
    }
  }

  /// Save sessions to file
  Future<void> _saveSessions() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$_sessionsFileName');
      
      final jsonList = _sessions.map((s) => s.toJson()).toList();
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(jsonList),
      );
    } catch (e) {
      debugPrint('Error saving sessions: $e');
    }
  }

  /// Clear all sessions
  Future<void> clearAllSessions() async {
    _sessions.clear();
    await _saveSessions();
    notifyListeners();
  }
}
