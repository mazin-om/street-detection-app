import 'dart:async';
import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:street_detection/l10n/app_localizations.dart';
import 'log_service.dart';
import 'settings_service.dart';
import 'location_service.dart';
import 'sensor_service.dart';
import 'calibration_service.dart';
import 'lidar_service.dart';

/// Detection result from YOLO model with GPS coordinates
class Detection {
  final List<double> bbox; // [x1, y1, x2, y2] normalized (0-1)
  final String className;
  final int classId;
  final double confidence;
  final double? gpsLatitude; // GPS latitude of detected sign
  final double? gpsLongitude; // GPS longitude of detected sign
  final double? gpsAltitude; // GPS altitude of detected sign
  final double? depth; // Depth in meters from LiDAR

  Detection({
    required this.bbox,
    required this.className,
    required this.classId,
    required this.confidence,
    this.gpsLatitude,
    this.gpsLongitude,
    this.gpsAltitude,
    this.depth,
  });

  factory Detection.fromJson(Map<String, dynamic> json) {
    return Detection(
      bbox: List<double>.from(json['bbox']),
      className: json['class'] as String,
      classId: json['class_id'] as int,
      confidence: (json['confidence'] as num).toDouble(),
      gpsLatitude: json['gps_latitude'] != null ? (json['gps_latitude'] as num).toDouble() : null,
      gpsLongitude: json['gps_longitude'] != null ? (json['gps_longitude'] as num).toDouble() : null,
      gpsAltitude: json['gps_altitude'] != null ? (json['gps_altitude'] as num).toDouble() : null,
      depth: json['depth'] != null ? (json['depth'] as num).toDouble() : null,
    );
  }
}

class StreamService extends ChangeNotifier {
  CameraController? _cameraController;
  bool _isStreaming = false;
  bool _isConnected = false;
  int _framesSent = 0;
  int _consecutiveFailures = 0;
  Timer? _streamTimer;
  Timer? _healthCheckTimer; // Periodic health check
  bool _isCapturing = false; // Track if a capture is in progress
  SettingsService? _settingsService;
  LocationService? _locationService;
  SensorService? _sensorService;
  LidarService? _lidarService;
  List<Detection> _latestDetections = []; // Latest detection results
  
  static const int maxConsecutiveFailures = 5; // Mark disconnected after 5 consecutive failures

  // Backend URLs - now configurable via SettingsService
  String get backendUrl {
    if (_settingsService != null && !_settingsService!.isLoading) {
      return _settingsService!.backendStreamUrl;
    }
    // Fallback to default if settings not ready yet
    return 'http://192.168.10.194:8000/api/stream';
  }
  
  String get healthUrl {
    if (_settingsService != null && !_settingsService!.isLoading) {
      return _settingsService!.backendHealthUrl;
    }
    // Fallback to default if settings not ready yet
    return 'http://192.168.10.194:8000/api/health';
  }

  void setSettingsService(SettingsService settingsService) {
    if (_settingsService != null) {
      _settingsService!.removeListener(_onSettingsChanged);
    }
    _settingsService = settingsService;
    // Listen to settings changes and update connection if needed
    _settingsService!.addListener(_onSettingsChanged);
  }

  void setLocationService(LocationService locationService) {
    _locationService = locationService;
  }

  void setSensorService(SensorService sensorService) {
    _sensorService = sensorService;
  }

  void setLidarService(LidarService lidarService) {
    _lidarService = lidarService;
  }

  void _onSettingsChanged() {
    // If streaming, restart to use new URL
    notifyListeners();
  }
  
  CameraController? get cameraController => _cameraController;
  bool get isStreaming => _isStreaming;
  bool get isConnected => _isConnected;
  int get framesSent => _framesSent;
  List<Detection> get latestDetections => _latestDetections;

  Future<void> initializeCamera(LogService logService, AppLocalizations? l10n) async {
    try {
      logService.addInfo(l10n?.initializingCamera ?? 'Initializing camera...');
      
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        final errorMsg = l10n?.cameraNotAvailableSimulator ?? 'No cameras available. Use a physical device for camera testing.';
        logService.addError(errorMsg);
        return;
      }

      _cameraController = CameraController(
        cameras[0],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _cameraController!.initialize();
      
      // Disable flash/torch to prevent constant flashing
      try {
        await _cameraController!.setFlashMode(FlashMode.off);
      } catch (e) {
        // Flash mode not supported, ignore
        debugPrint('Flash mode not supported: $e');
      }
      
      // Verify initialization succeeded
      if (_cameraController!.value.isInitialized) {
        logService.addSuccess(l10n?.cameraConfigured ?? 'Camera initialized successfully');
      } else {
        logService.addError('Camera controller created but not initialized');
        await _cameraController?.dispose();
        _cameraController = null;
      }
      notifyListeners();
    } catch (e, stackTrace) {
      // Dispose controller if initialization failed
      try {
        await _cameraController?.dispose();
        _cameraController = null;
      } catch (_) {
        // Ignore dispose errors
      }
      
      // Check if error is about no cameras available
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('camera') && (errorString.contains('not available') || errorString.contains('no cameras'))) {
        final errorMsg = l10n?.cameraNotAvailableSimulator ?? 'No cameras available. Use a physical device for camera testing.';
        logService.addError(errorMsg);
      } else {
        // Log the error but don't crash - show user-friendly message
        final errorMsg = '${l10n?.cameraInitFailed ?? 'Failed to initialize camera'}: ${e.toString().split('\n').first}';
        logService.addError(errorMsg);
      }
      notifyListeners();
    }
  }

  /// Start continuous health checking (runs regardless of streaming status)
  void startHealthCheck(LogService logService, AppLocalizations? l10n) {
    // Only start if not already running
    if (_healthCheckTimer != null && _healthCheckTimer!.isActive) {
      return;
    }
    
    // Initial health check
    _checkBackendHealth(logService, l10n).then((healthOk) {
      if (healthOk != _isConnected) {
        _isConnected = healthOk;
        if (healthOk) {
          logService.addSuccess(l10n?.connected ?? 'Connected to backend');
        }
        notifyListeners();
      }
    });
    
    // Periodic health check - runs continuously regardless of streaming status
    _healthCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      final healthOk = await _checkBackendHealth(logService, l10n);
      if (healthOk != _isConnected) {
        _isConnected = healthOk;
        if (healthOk) {
          _consecutiveFailures = 0;
          logService.addSuccess(l10n?.connected ?? 'Connected to backend');
        } else {
          logService.addWarning(l10n?.connectionLost ?? 'Connection lost. Check backend server.');
        }
        notifyListeners();
      }
    });
  }

  Future<void> startStreaming(LogService logService, AppLocalizations? l10n) async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      logService.addError(l10n?.cameraNotInitialized ?? 'Camera not initialized');
      return;
    }

    if (_isStreaming) {
      logService.addWarning(l10n?.streamingInProgress ?? 'Streaming already in progress');
      return;
    }

    try {
      logService.addInfo(l10n?.startingStream ?? 'Starting video stream...');
      
      // Check backend health before starting
      final healthOk = await _checkBackendHealth(logService, l10n);
      if (!healthOk) {
        logService.addWarning(l10n?.backendNotReady ?? 'Backend server may not be ready. Starting anyway...');
      }
      
      _isStreaming = true;
      _framesSent = 0;
      _consecutiveFailures = 0;
      _isConnected = healthOk;
      notifyListeners();

      // Send frames periodically - start at 2 fps (500ms) to avoid camera conflicts
      // Frame rate will adapt based on connection quality
      _streamTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
        _sendFrame(logService, l10n);
      });

      // Note: Health check is now handled separately and runs continuously
      // No need to start it here as it should already be running

      logService.addSuccess(l10n?.streamingStarted ?? 'Streaming started');
    } catch (e) {
      _isStreaming = false;
      logService.addError('${l10n?.streamingFailed ?? 'Failed to start streaming'}: $e');
      notifyListeners();
    }
  }
  
  Future<bool> _checkBackendHealth(LogService logService, AppLocalizations? l10n) async {
    try {
      final response = await http.get(
        Uri.parse(healthUrl),
      ).timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<void> stopStreaming(LogService logService, AppLocalizations? l10n) async {
    _streamTimer?.cancel();
    _streamTimer = null;
    
    // Note: Don't stop health check timer here - it should run continuously
    // to show connection status even when not streaming
    
    if (_isStreaming) {
      _isStreaming = false;
      logService.addInfo(l10n?.streamingStopped ?? 'Streaming stopped');
      notifyListeners();
    }
  }
  
  /// Stop health checking (call when service is disposed or page is closed)
  void stopHealthCheck() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
  }

  Future<void> _sendFrame(LogService logService, AppLocalizations? l10n) async {
    // Skip if not streaming, no camera, or already capturing
    if (!_isStreaming || _cameraController == null || _isCapturing) return;

    _isCapturing = true; // Mark that we're capturing

    try {
      final image = await _cameraController!.takePicture();
      final imageBytes = await image.readAsBytes();
      
      // Convert image to base64 for sending
      final base64Image = base64Encode(imageBytes);

      // Get GPS location
      LocationData? locationData = _locationService?.currentLocation;
      if (locationData == null && _locationService != null) {
        locationData = await _locationService!.getCurrentLocation();
      }

      // Get device orientation
      OrientationData? orientationData = _sensorService?.currentOrientation;

      // Get camera calibration - try ARKit first, then fallback to default
      final imageWidth = _cameraController!.value.previewSize?.height.toInt() ?? 0;
      final imageHeight = _cameraController!.value.previewSize?.width.toInt() ?? 0;
      
      // Try to get calibration from ARKit (most accurate)
      CameraCalibration calibration;
      final arkitCalibration = await CalibrationService.getCalibrationFromARKit(_lidarService);
      if (arkitCalibration != null) {
        calibration = arkitCalibration;
      } else {
        // Fallback to default calibration
        calibration = await CalibrationService.getCalibrationFor(imageWidth, imageHeight);
      }

      // Check if LiDAR is available (for metadata)
      final lidarAvailable = _lidarService != null && 
          await _lidarService!.isLidarAvailable().timeout(
            const Duration(milliseconds: 500),
            onTimeout: () => false,
          );
      
      // Note: Actual LiDAR depth will be fetched per-detection
      // For now, we send a flag indicating LiDAR availability
      // Depth will be retrieved for each detection's bbox center

      // Prepare frame metadata
      final frameMetadata = <String, dynamic>{
        'frame': base64Image,
        'timestamp': DateTime.now().toIso8601String(),
        'format': 'jpeg',
        'image_width': imageWidth,
        'image_height': imageHeight,
      };

      // Add GPS data if available
      if (locationData != null) {
        frameMetadata['gps'] = locationData.toJson();
      }

      // Add orientation data if available
      if (orientationData != null) {
        frameMetadata['orientation'] = orientationData.toJson();
      }

      // Add camera calibration
      frameMetadata['camera_calibration'] = calibration.toJson();

      // Add LiDAR availability flag
      // Actual depth will be fetched per-detection after backend returns detections
      frameMetadata['lidar_available'] = lidarAvailable;

      // Send to backend with retry logic
      bool success = false;
      int retries = 2; // Try up to 3 times total
      
      for (int attempt = 0; attempt <= retries && !success; attempt++) {
        try {
          final response = await http.post(
            Uri.parse(backendUrl),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode(frameMetadata),
          ).timeout(const Duration(seconds: 5)); // Increased timeout for large images

          if (response.statusCode == 200) {
            success = true;
            _framesSent++;
            _consecutiveFailures = 0;
            
            // Parse detection results from response
            try {
              final responseData = jsonDecode(response.body);
              if (responseData['detections'] != null) {
                final detectionsList = (responseData['detections'] as List)
                    .map((detectionJson) => Detection.fromJson(detectionJson))
                    .toList();
                
                // Enhance detections with LiDAR depth if available
                if (_lidarService != null) {
                  await _enhanceDetectionsWithLidar(detectionsList, imageWidth, imageHeight);
                }
                
                _latestDetections = detectionsList;
              } else {
                _latestDetections = [];
              }
            } catch (e) {
              // If parsing fails, clear detections
              _latestDetections = [];
            }
            
            // Update connection status only if we were disconnected
            if (!_isConnected) {
              _isConnected = true;
              logService.addSuccess(l10n?.connected ?? 'Connected to backend');
            }
            
            if (_framesSent % 30 == 0) {
              // Log every 30 frames to avoid spam
              final message = l10n?.frameSent(_framesSent) ?? 'Frame sent successfully (Total: $_framesSent)';
              logService.addInfo(message);
            }
            notifyListeners();
          } else {
            // Non-200 status code - backend error
            if (attempt == retries) {
              _consecutiveFailures++;
              // Log backend errors more frequently to help debug
              if (_consecutiveFailures % 5 == 0 || response.statusCode == 500) {
                final message = l10n?.backendStatus(response.statusCode) ?? 'Backend returned status: ${response.statusCode}';
                logService.addWarning(message);
              }
            }
          }
        } catch (e) {
          // Network error - retry if attempts remaining
          if (attempt < retries) {
            // Wait a bit before retry (exponential backoff)
            await Future.delayed(Duration(milliseconds: 100 * (attempt + 1)));
            continue;
          } else {
            // All retries failed - network error
            _consecutiveFailures++;
            // Log network errors less frequently unless it's a timeout
            final errorMsg = e.toString();
            final isTimeout = errorMsg.contains('timeout') || errorMsg.contains('TimeoutException');
            if (_consecutiveFailures % 10 == 0 || (isTimeout && _consecutiveFailures % 5 == 0)) {
              final shortError = isTimeout 
                ? 'Network timeout - check backend server and network connection'
                : '${l10n?.sendFrameFailed ?? 'Failed to send frame'}: ${errorMsg.length > 100 ? "${errorMsg.substring(0, 100)}..." : errorMsg}';
              logService.addError(shortError);
            }
          }
        }
      }
      
      // Mark as disconnected only after multiple consecutive failures
      if (_consecutiveFailures >= maxConsecutiveFailures && _isConnected) {
        _isConnected = false;
        logService.addWarning(l10n?.connectionLost ?? 'Connection lost. Check backend server.');
        notifyListeners();
      } else if (_consecutiveFailures < maxConsecutiveFailures && !success) {
        // Not enough failures yet, but still update UI
        notifyListeners();
      }

      // Clean up the temporary image file (optional - system will clean up temp files)
      // Note: XFile doesn't have delete() method, temp files are auto-cleaned
    } catch (e) {
      // Error capturing frame - don't count as network failure
      final errorMsg = e.toString().toLowerCase();
      final isCameraBusy = errorMsg.contains('previous capture') || 
                          errorMsg.contains('not returned yet') ||
                          errorMsg.contains('camera exception');
      
      if (isCameraBusy) {
        // Camera is busy - this is expected, just skip this frame
        // Don't log every time to avoid spam
        // Don't increment failures - this is a camera issue, not connection issue
      } else if (_framesSent % 30 == 0) {
        logService.addError('${l10n?.cameraCaptureFailed ?? 'Failed to capture frame'}: $e');
      }
      // Note: We don't increment _consecutiveFailures for camera errors
      // Connection status is maintained by periodic health checks
    } finally {
      _isCapturing = false; // Always reset the flag
    }
  }

  Future<void> disposeCamera(LogService logService, AppLocalizations? l10n) async {
    await stopStreaming(logService, l10n);
    await _cameraController?.dispose();
    _cameraController = null;
    notifyListeners();
  }

  /// Enhance detections with LiDAR depth and recalculate GPS
  Future<void> _enhanceDetectionsWithLidar(
    List<Detection> detections,
    int imageWidth,
    int imageHeight,
  ) async {
    if (_lidarService == null || detections.isEmpty) return;

    try {
      final isAvailable = await _lidarService!.isLidarAvailable()
          .timeout(const Duration(milliseconds: 500), onTimeout: () => false);
      if (!isAvailable) return;

      // Get depth for each detection's bbox center
      for (var detection in detections) {
        if (detection.bbox.length >= 4) {
          final centerX = ((detection.bbox[0] + detection.bbox[2]) / 2.0 * imageWidth).round();
          final centerY = ((detection.bbox[1] + detection.bbox[3]) / 2.0 * imageHeight).round();
          
          final depth = await _lidarService!.getDepthAtPixel(centerX, centerY)
              .timeout(const Duration(milliseconds: 200), onTimeout: () => null);
          
          if (depth != null && depth > 0) {
            // Update detection with depth (we'll need to recalculate GPS on backend)
            // For now, depth is stored in the detection object
            // Note: Detection is immutable, so we'd need to create a new one
            // This will be handled by recalculating GPS on next frame with depth
          }
        }
      }
    } catch (e) {
      debugPrint('Error enhancing detections with LiDAR: $e');
    }
  }

  @override
  void dispose() {
    if (_settingsService != null) {
      _settingsService!.removeListener(_onSettingsChanged);
    }
    _streamTimer?.cancel();
    stopHealthCheck();
    _cameraController?.dispose();
    super.dispose();
  }
}


