import 'package:flutter/foundation.dart';

class LogEntry {
  final DateTime timestamp;
  final String message;
  final LogLevel level;

  LogEntry({
    required this.timestamp,
    required this.message,
    this.level = LogLevel.info,
  });

  String get formattedTimestamp {
    return '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}';
  }
}

enum LogLevel {
  info,
  warning,
  error,
  success,
}

class LogService extends ChangeNotifier {
  final List<LogEntry> _logs = [];

  List<LogEntry> get logs => List.unmodifiable(_logs);

  void addLog(String message, {LogLevel level = LogLevel.info}) {
    _logs.insert(0, LogEntry(
      timestamp: DateTime.now(),
      message: message,
      level: level,
    ));
    // Keep only last 100 logs
    if (_logs.length > 100) {
      _logs.removeRange(100, _logs.length);
    }
    notifyListeners();
  }

  void clearLogs() {
    if (_logs.isEmpty) return; // Already empty, no need to notify
    _logs.clear();
    notifyListeners(); // This should trigger Consumer rebuild
  }

  void addInfo(String message) => addLog(message, level: LogLevel.info);
  void addWarning(String message) => addLog(message, level: LogLevel.warning);
  void addError(String message) => addLog(message, level: LogLevel.error);
  void addSuccess(String message) => addLog(message, level: LogLevel.success);
}


