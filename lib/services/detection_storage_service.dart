import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:camera/camera.dart';
import 'package:archive/archive.dart';

/// Detection with all required fields for storage
class StoredDetection {
  final String detectionId;
  final String sessionId;
  final String objectType;
  final double confidence;
  final List<double> bbox; // [x1, y1, x2, y2] normalized (0-1) - bounding box coordinates
  final DateTime timestamp; // Detection timestamp
  final double latitude; // Calculated GPS latitude of the object
  final double longitude; // Calculated GPS longitude of the object
  final String? imagePath; // Path to the image file containing this detection

  StoredDetection({
    required this.detectionId,
    required this.sessionId,
    required this.objectType,
    required this.confidence,
    required this.bbox,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.imagePath,
  });

  /// Convert to GeoJSON Feature format
  Map<String, dynamic> toGeoJsonFeature(int featureId) {
    return {
      'type': 'Feature',
      'id': featureId,
      'geometry': {
        'type': 'Point',
        'coordinates': [longitude, latitude], // GeoJSON uses [lon, lat] order
      },
      'properties': {
        'OBJECTID': featureId,
        'Asset_ID': detectionId, // Use detection_id as Asset_ID
        'Name': objectType, // Object type (e.g., "pedestrian_sign", "stop_sign")
        'District_ID': null, // Not available
        'Gov_ID': null, // Not available
        'Wlyt_ID': null, // Not available
        'Road_ID': null, // Not available
        'Latitude': latitude,
        'Longitude': longitude,
        'GlobalID': detectionId, // Use detection_id as GlobalID
        'confidence': confidence,
        'bbox': bbox, // Bounding box coordinates [x1, y1, x2, y2] normalized (0-1)
        'timestamp': timestamp.toIso8601String(),
        'session_id': sessionId,
        'image_path': imagePath, // Path to the image file
        'ai': true, // Indicates this detection was made using AI
      },
    };
  }
}

class DetectionStorageService extends ChangeNotifier {
  final List<StoredDetection> _acceptedDetections = [];
  String? _deviceId;
  static const _uuid = Uuid();
  
  List<StoredDetection> get acceptedDetections => List.unmodifiable(_acceptedDetections);
  int get acceptedCount => _acceptedDetections.length;
  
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
  
  /// Round GPS coordinates to 10 decimals for maximum precision
  double _roundCoordinate(double value) {
    return double.parse(value.toStringAsFixed(10));
  }
  
  // Cache for frame images (frame number -> image path) - saves image once per frame
  final Map<int, String> _frameImageCache = {};
  
  /// Save image file for a frame and return the path (only saves once per frame)
  Future<String?> _saveImageFile(XFile imageFile, int frameNumber, String sessionId) async {
    try {
      // Check if we already saved this frame's image
      if (_frameImageCache.containsKey(frameNumber)) {
        return _frameImageCache[frameNumber];
      }
      
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${directory.path}/session_images');
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }
      
      // Generate filename: session_{sessionId}_frame_{frameNumber}.jpg
      final filename = 'session_${sessionId}_frame_$frameNumber.jpg';
      final imagePath = '${imagesDir.path}/$filename';
      
      // Copy the image file
      await File(imagePath).writeAsBytes(await imageFile.readAsBytes());
      
      // Cache the path so other detections from same frame reuse it
      _frameImageCache[frameNumber] = imagePath;
      
      debugPrint('Image saved for frame $frameNumber: $imagePath');
      return imagePath;
    } catch (e) {
      debugPrint('Error saving image: $e');
      return null;
    }
  }
  
  /// Get or save image path for a frame (used to link detections to images)
  Future<String?> getOrSaveFrameImage(XFile? imageFile, int? frameNumber, String sessionId) async {
    if (imageFile == null || frameNumber == null) {
      return null;
    }
    
    // Check cache first
    if (_frameImageCache.containsKey(frameNumber)) {
      return _frameImageCache[frameNumber];
    }
    
    // Save image for this frame
    return await _saveImageFile(imageFile, frameNumber, sessionId);
  }
  
  /// Add a detection (no deduplication - all detections are accepted)
  /// Returns true (always accepts)
  Future<bool> addDetection({
    required String sessionId,
    required String objectType,
    required double confidence,
    required List<double> bbox,
    required double objectLatitude,
    required double objectLongitude,
    String? imagePath, // Image path (already saved, just link it)
  }) async {
    // Round object GPS coordinates
    final roundedLat = _roundCoordinate(objectLatitude);
    final roundedLon = _roundCoordinate(objectLongitude);
    
    final detectionTime = DateTime.now();
    final detectionId = _uuid.v4();
    
    // Create and store detection (always accept)
    final detection = StoredDetection(
      detectionId: detectionId,
      sessionId: sessionId,
      objectType: objectType,
      confidence: confidence,
      bbox: bbox,
      timestamp: detectionTime,
      latitude: roundedLat,
      longitude: roundedLon,
      imagePath: imagePath, // Link to the image
    );
    
    _acceptedDetections.add(detection);
    notifyListeners();
    return true;
  }
  
  /// Clear frame image cache (called when session starts)
  void clearImageCache() {
    _frameImageCache.clear();
  }
  
  /// Clear all detections and image cache (called when session starts)
  void clearDetections() {
    _acceptedDetections.clear();
    clearImageCache();
    notifyListeners();
  }
  
  /// Save detections to GeoJSON file (matching Tree.geojson structure)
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
      final filename = 'session_${sessionId}_$timestamp.geojson';
      final filePath = '$documentsPath/$filename';
      
      // Convert detections to GeoJSON FeatureCollection format
      final features = <Map<String, dynamic>>[];
      for (int i = 0; i < _acceptedDetections.length; i++) {
        features.add(_acceptedDetections[i].toGeoJsonFeature(i + 1));
      }
      
      // Prepare GeoJSON FeatureCollection (matching Tree.geojson structure)
      final jsonData = {
        'type': 'FeatureCollection',
        'crs': {
          'type': 'name',
          'properties': {
            'name': 'EPSG:4326', // WGS84 (GPS coordinates)
          },
        },
        'features': features,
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
  
  /// Create a zip file containing all images for a session
  Future<String?> createSessionImagesZip(String sessionId) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${directory.path}/session_images');
      
      if (!await imagesDir.exists()) {
        debugPrint('Images directory does not exist');
        return null;
      }
      
      // Find all images for this session
      final sessionImagePattern = RegExp('^session_${sessionId}_frame_\\d+\\.jpg\$');
      final imageFiles = <File>[];
      
      await for (final entity in imagesDir.list()) {
        if (entity is File) {
          final filename = entity.path.split('/').last;
          if (sessionImagePattern.hasMatch(filename)) {
            imageFiles.add(entity);
          }
        }
      }
      
      if (imageFiles.isEmpty) {
        debugPrint('No images found for session $sessionId');
        return null;
      }
      
      // Create zip archive
      final archive = Archive();
      
      for (final imageFile in imageFiles) {
        final filename = imageFile.path.split('/').last;
        final imageBytes = await imageFile.readAsBytes();
        archive.addFile(ArchiveFile(filename, imageBytes.length, imageBytes));
      }
      
      // Save zip file
      final zipEncoder = ZipEncoder();
      final zipData = zipEncoder.encode(archive);
      
      if (zipData == null) {
        debugPrint('Failed to encode zip archive');
        return null;
      }
      
      final zipFilename = 'session_${sessionId}_images.zip';
      final zipPath = '${directory.path}/$zipFilename';
      final zipFile = File(zipPath);
      await zipFile.writeAsBytes(zipData);
      
      debugPrint('Created zip file: $zipPath with ${imageFiles.length} images');
      return zipPath;
    } catch (e) {
      debugPrint('Error creating images zip: $e');
      return null;
    }
  }
  
  /// Get statistics
  Map<String, dynamic> getStatistics() {
    return {
      'accepted_detections': _acceptedDetections.length,
    };
  }
}
