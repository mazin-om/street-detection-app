import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:uuid/uuid.dart';

/// Detection with all required fields for storage
class StoredDetection {
  final String detectionId;
  final String sessionId;
  final String objectType;
  final double confidence;
  final List<double> bbox; // [x1, y1, x2, y2] normalized
  final double gpsLatitude;
  final double gpsLongitude;
  final double? gpsAltitude;
  final double gpsAccuracy;
  final DateTime gpsTimestamp;
  final DateTime detectionTimestamp;
  final double? distanceFromRoad;
  final String? side; // "left" or "right"
  final double? bearing; // 0-360 degrees

  StoredDetection({
    required this.detectionId,
    required this.sessionId,
    required this.objectType,
    required this.confidence,
    required this.bbox,
    required this.gpsLatitude,
    required this.gpsLongitude,
    this.gpsAltitude,
    required this.gpsAccuracy,
    required this.gpsTimestamp,
    required this.detectionTimestamp,
    this.distanceFromRoad,
    this.side,
    this.bearing,
  });

  Map<String, dynamic> toJson() {
    return {
      'detection_id': detectionId,
      'session_id': sessionId,
      'object_type': objectType,
      'confidence': confidence,
      'bbox': bbox,
      'gps': {
        'latitude': gpsLatitude,
        'longitude': gpsLongitude,
        'altitude': gpsAltitude,
        'accuracy': gpsAccuracy,
        'timestamp': gpsTimestamp.toIso8601String(),
      },
      'spatial_offset': {
        'distance_from_road': distanceFromRoad,
        'side': side,
        'bearing': bearing,
      },
      'timestamp': detectionTimestamp.toIso8601String(),
    };
  }
}

class DetectionStorageService extends ChangeNotifier {
  final List<StoredDetection> _acceptedDetections = [];
  final Map<String, DateTime> _dedupBuffer = {}; // key -> timestamp
  String? _deviceId;
  static const _uuid = Uuid();
  
  // Deduplication settings
  static const int dedupTimeWindowSeconds = 15;
  static const int dedupBufferMaxAgeSeconds = 30;
  static const int dedupBufferMaxSize = 1000;
  
  List<StoredDetection> get acceptedDetections => List.unmodifiable(_acceptedDetections);
  int get acceptedCount => _acceptedDetections.length;
  int get duplicatesFiltered => _dedupBuffer.length - _acceptedDetections.length;
  
  DetectionStorageService() {
    _initializeDeviceId();
  }
  
  Future<void> _initializeDeviceId() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        _deviceId = iosInfo.identifierForVendor ?? 'unknown-ios';
      } else if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        _deviceId = androidInfo.id;
      } else {
        _deviceId = 'unknown-platform';
      }
    } catch (e) {
      debugPrint('Error getting device ID: $e');
      _deviceId = 'unknown-device';
    }
  }
  
  /// Round GPS coordinates to 5 decimals
  double _roundTo5Decimals(double value) {
    return double.parse(value.toStringAsFixed(5));
  }
  
  /// Generate deduplication key
  String _generateDedupKey(double lat, double lon, String objectType) {
    final roundedLat = _roundTo5Decimals(lat);
    final roundedLon = _roundTo5Decimals(lon);
    return '${roundedLat}_${roundedLon}_$objectType';
  }
  
  /// Check if detection should be accepted (not a duplicate)
  bool _shouldAcceptDetection(String key, DateTime timestamp) {
    // Check if key exists in buffer
    if (_dedupBuffer.containsKey(key)) {
      final lastSeen = _dedupBuffer[key]!;
      final timeDiff = timestamp.difference(lastSeen).inSeconds;
      
      // If seen within time window, it's a duplicate
      if (timeDiff < dedupTimeWindowSeconds) {
        return false;
      }
    }
    
    // Accept detection and update buffer
    _dedupBuffer[key] = timestamp;
    return true;
  }
  
  /// Clean up old entries from dedup buffer
  void _cleanupDedupBuffer() {
    final now = DateTime.now();
    final keysToRemove = <String>[];
    
    // Remove entries older than max age
    _dedupBuffer.forEach((key, timestamp) {
      final age = now.difference(timestamp).inSeconds;
      if (age > dedupBufferMaxAgeSeconds) {
        keysToRemove.add(key);
      }
    });
    
    for (final key in keysToRemove) {
      _dedupBuffer.remove(key);
    }
    
    // If still too large, remove oldest entries
    if (_dedupBuffer.length > dedupBufferMaxSize) {
      final sortedEntries = _dedupBuffer.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      
      final toRemove = sortedEntries.length - dedupBufferMaxSize;
      for (int i = 0; i < toRemove; i++) {
        _dedupBuffer.remove(sortedEntries[i].key);
      }
    }
  }
  
  /// Add a detection (with deduplication)
  /// Returns true if accepted, false if duplicate
  bool addDetection({
    required String sessionId,
    required String objectType,
    required double confidence,
    required List<double> bbox,
    required double gpsLatitude,
    required double gpsLongitude,
    double? gpsAltitude,
    required double gpsAccuracy,
    required DateTime gpsTimestamp,
    double? distanceFromRoad,
    String? side,
    double? bearing,
  }) {
    // Round GPS coordinates
    final roundedLat = _roundTo5Decimals(gpsLatitude);
    final roundedLon = _roundTo5Decimals(gpsLongitude);
    
    // Generate dedup key
    final key = _generateDedupKey(roundedLat, roundedLon, objectType);
    final detectionTime = DateTime.now();
    
    // Check if should accept
    if (!_shouldAcceptDetection(key, detectionTime)) {
      // Duplicate detected
      return false;
    }
    
    // Clean up buffer periodically
    if (_dedupBuffer.length % 50 == 0) {
      _cleanupDedupBuffer();
    }
    
    // Create and store detection
    final detection = StoredDetection(
      detectionId: _uuid.v4(),
      sessionId: sessionId,
      objectType: objectType,
      confidence: confidence,
      bbox: bbox,
      gpsLatitude: roundedLat,
      gpsLongitude: roundedLon,
      gpsAltitude: gpsAltitude,
      gpsAccuracy: gpsAccuracy,
      gpsTimestamp: gpsTimestamp,
      detectionTimestamp: detectionTime,
      distanceFromRoad: distanceFromRoad,
      side: side,
      bearing: bearing,
    );
    
    _acceptedDetections.add(detection);
    notifyListeners();
    return true;
  }
  
  /// Clear dedup buffer (called when session starts)
  void clearDedupBuffer() {
    _dedupBuffer.clear();
    debugPrint('Dedup buffer cleared');
  }
  
  /// Clear all detections (called when session starts)
  void clearDetections() {
    _acceptedDetections.clear();
    notifyListeners();
  }
  
  /// Save detections to JSON file
  Future<String?> saveSessionToFile(String sessionId, DateTime sessionStartTime) async {
    if (_acceptedDetections.isEmpty) {
      debugPrint('No detections to save');
      // Still save empty file
    }
    
    try {
      // Get documents directory
      final directory = await getApplicationDocumentsDirectory();
      final documentsPath = directory.path;
      
      // Generate filename
      final timestamp = sessionStartTime.toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-')
          .substring(0, 19); // YYYY-MM-DDTHH-MM-SS
      final filename = 'session_${sessionId}_$timestamp.json';
      final filePath = '$documentsPath/$filename';
      
      // Prepare JSON data
      final jsonData = {
        'session_id': sessionId,
        'timestamp': sessionStartTime.toIso8601String(),
        'device_id': _deviceId ?? 'unknown-device',
        'detections': _acceptedDetections.map((d) => d.toJson()).toList(),
      };
      
      // Write to file
      final file = File(filePath);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(jsonData),
      );
      
      debugPrint('Session saved to: $filePath');
      return filePath;
    } catch (e) {
      debugPrint('Error saving session to file: $e');
      return null;
    }
  }
  
  /// Get statistics
  Map<String, dynamic> getStatistics() {
    return {
      'accepted_detections': _acceptedDetections.length,
      'dedup_buffer_size': _dedupBuffer.length,
      'duplicates_filtered': _dedupBuffer.length > _acceptedDetections.length 
          ? _dedupBuffer.length - _acceptedDetections.length 
          : 0,
    };
  }
}
