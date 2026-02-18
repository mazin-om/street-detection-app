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
import 'session_manager.dart';
import 'detection_storage_service.dart';

/// Detection result from backend (simplified for overlay rendering)
class Detection {
  final List<double> bbox; // [x1, y1, x2, y2] normalized (0-1)
  final String objectType;
  final double confidence;
  final double objectLatitude; // Calculated GPS latitude of the object
  final double objectLongitude; // Calculated GPS longitude of the object

  Detection({
    required this.bbox,
    required this.objectType,
    required this.confidence,
    required this.objectLatitude,
    required this.objectLongitude,
  });

  factory Detection.fromJson(Map<String, dynamic> json) {
    return Detection(
      bbox: List<double>.from(json['bbox']),
      objectType: json['object_type'] as String? ?? json['class'] as String? ?? 'unknown',
      confidence: (json['confidence'] as num).toDouble(),
      objectLatitude: (json['object_latitude'] as num?)?.toDouble() ?? 0.0,
      objectLongitude: (json['object_longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class StreamService extends ChangeNotifier {
  CameraController? _cameraController;
  bool _isStreaming = false;
  bool _isConnected = false;
  int _framesAnalyzed = 0; // Total frames processed
  int _framesSent = 0; // Frames actually sent to backend
  int _detectionsReceived = 0; // Total detections received
  int _consecutiveFailures = 0;
  Timer? _streamTimer;
  Timer? _healthCheckTimer;
  bool _isRequestInFlight = false; // In-flight limiter
  SettingsService? _settingsService;
  LocationService? _locationService;
  SensorService? _sensorService;
  SessionManager? _sessionManager;
  DetectionStorageService? _detectionStorage;
  List<Detection> _latestDetections = []; // Latest detection results for overlay
  
  // Manual bearing value (0-360) - only used if bearing source is 'manual'
  double? _manualBearing;
  
  static const int maxConsecutiveFailures = 5;
  static const int frameSkipInterval = 3; // Send every 3rd frame

  // Backend URLs
  String get inferUrl {
    if (_settingsService != null && !_settingsService!.isLoading) {
      final baseUrl = _settingsService!.backendUrl;
      return '$baseUrl/infer';
    }
    return 'http://192.168.10.186:8000/infer';
  }
  
  String get healthUrl {
    if (_settingsService != null && !_settingsService!.isLoading) {
      return _settingsService!.backendHealthUrl;
    }
    return 'http://192.168.10.186:8000/api/health';
  }

  // Getters
  CameraController? get cameraController => _cameraController;
  bool get isStreaming => _isStreaming;
  bool get isConnected => _isConnected;
  int get framesAnalyzed => _framesAnalyzed;
  int get framesSent => _framesSent;
  int get detectionsReceived => _detectionsReceived;
  List<Detection> get latestDetections => _latestDetections;
  
  // Bearing getters/setters
  String get bearingSource => _settingsService?.bearingSource ?? 'gps';
  double? get manualBearing => _manualBearing;
  
  void setManualBearing(double? value) {
    _manualBearing = value;
    notifyListeners();
  }

  void setSettingsService(SettingsService settingsService) {
    if (_settingsService != null) {
      _settingsService!.removeListener(_onSettingsChanged);
    }
    _settingsService = settingsService;
    _settingsService!.addListener(_onSettingsChanged);
  }

  void setLocationService(LocationService locationService) {
    _locationService = locationService;
  }

  void setSensorService(SensorService sensorService) {
    _sensorService = sensorService;
  }

  void setSessionManager(SessionManager sessionManager) {
    _sessionManager = sessionManager;
  }

  void setDetectionStorage(DetectionStorageService detectionStorage) {
    _detectionStorage = detectionStorage;
  }

  void _onSettingsChanged() {
    notifyListeners();
  }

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
      
      try {
        await _cameraController!.setFlashMode(FlashMode.off);
      } catch (e) {
        debugPrint('Flash mode not supported: $e');
      }
      
      if (_cameraController!.value.isInitialized) {
        logService.addSuccess(l10n?.cameraConfigured ?? 'Camera initialized successfully');
      } else {
        logService.addError('Camera controller created but not initialized');
        await _cameraController?.dispose();
        _cameraController = null;
      }
      notifyListeners();
    } catch (e, stackTrace) {
      try {
        await _cameraController?.dispose();
        _cameraController = null;
      } catch (_) {}
      
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('camera') && (errorString.contains('not available') || errorString.contains('no cameras'))) {
        final errorMsg = l10n?.cameraNotAvailableSimulator ?? 'No cameras available. Use a physical device for camera testing.';
        logService.addError(errorMsg);
      } else {
        final errorMsg = '${l10n?.cameraInitFailed ?? 'Failed to initialize camera'}: ${e.toString().split('\n').first}';
        logService.addError(errorMsg);
      }
      notifyListeners();
    }
  }

  void startHealthCheck(LogService logService, AppLocalizations? l10n) {
    if (_healthCheckTimer != null && _healthCheckTimer!.isActive) {
      return;
    }
    
    _checkBackendHealth(logService, l10n).then((healthOk) {
      if (healthOk != _isConnected) {
        _isConnected = healthOk;
        if (healthOk) {
          logService.addSuccess(l10n?.connected ?? 'Connected to backend');
        }
        notifyListeners();
      }
    });
    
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

    // Check if session is active
    if (_sessionManager == null || !_sessionManager!.isSessionActive) {
      logService.addError('Session not active. Please start a session first.');
      return;
    }

    try {
      logService.addInfo(l10n?.startingStream ?? 'Starting video stream...');
      
      final healthOk = await _checkBackendHealth(logService, l10n);
      if (!healthOk) {
        logService.addWarning(l10n?.backendNotReady ?? 'Backend server may not be ready. Starting anyway...');
      }
      
      _isStreaming = true;
      _framesAnalyzed = 0;
      _framesSent = 0;
      _detectionsReceived = 0;
      _consecutiveFailures = 0;
      _isConnected = healthOk;
      notifyListeners();

      // Send frames periodically - check every frame but only send every 3rd
      _streamTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
        _processFrame(logService, l10n);
      });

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
    
    if (_isStreaming) {
      _isStreaming = false;
      logService.addInfo(l10n?.streamingStopped ?? 'Streaming stopped');
      notifyListeners();
    }
    
    // Clear detections from camera view
    clearDetections();
  }
  
  /// Clear all detections from the camera overlay
  void clearDetections() {
    if (_latestDetections.isNotEmpty) {
      debugPrint('Clearing ${_latestDetections.length} detections from camera view');
      _latestDetections = [];
      notifyListeners();
    }
  }
  
  void stopHealthCheck() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
  }

  Future<void> _processFrame(LogService logService, AppLocalizations? l10n) async {
    if (!_isStreaming || _cameraController == null) return;
    
    // Increment frame counter
    _framesAnalyzed++;
    final frameNumber = _sessionManager?.incrementFrameCounter() ?? _framesAnalyzed;
    
    // Frame skip logic: only send every 3rd frame
    if (frameNumber % frameSkipInterval != 0) {
      return;
    }
    
    // In-flight limiter: skip if previous request still running
    if (_isRequestInFlight) {
      return;
    }
    
    // Get GPS location
    LocationData? locationData = _locationService?.currentLocation;
    if (locationData == null && _locationService != null) {
      locationData = await _locationService!.getCurrentLocation();
    }
    
    // GPS quality gating: skip if accuracy > 30m
    if (locationData == null || locationData.accuracy > 30.0) {
      if (locationData != null && locationData.accuracy > 30.0) {
        debugPrint('GPS accuracy too low (${locationData.accuracy}m), skipping frame');
      }
      return;
    }
    
    // Send frame
    _sendFrame(frameNumber, locationData, logService, l10n);
  }

  Future<void> _sendFrame(
    int frameNumber,
    LocationData locationData,
    LogService logService,
    AppLocalizations? l10n,
  ) async {
    if (_isRequestInFlight) return;
    
    _isRequestInFlight = true;

    try {
      final image = await _cameraController!.takePicture();
      final imageBytes = await image.readAsBytes();
      
      // Get bearing based on source from settings
      final bearingSource = _settingsService?.bearingSource ?? 'gps';
      double bearing = 0.0; // Default to 0 (North) if not available
      if (bearingSource == 'gps' && locationData.heading >= 0) {
        bearing = locationData.heading;
      } else if (bearingSource == 'compass' && _sensorService?.currentOrientation != null) {
        // Use compass heading from sensor service
        final orientation = _sensorService!.currentOrientation!;
        bearing = orientation.heading;
      } else if (bearingSource == 'manual' && _manualBearing != null) {
        bearing = _manualBearing!;
      }

      // Get offset values from settings
      final leftOffsetM = _settingsService?.leftObjectOffsetMeters ?? 6.0;
      final rightOffsetM = _settingsService?.rightObjectOffsetMeters ?? 2.0;

      // Prepare request body
      final requestBody = {
        'session_id': _sessionManager?.sessionId ?? 'unknown',
        'frame_number': frameNumber,
        'gps_lat': locationData.latitude,
        'gps_lon': locationData.longitude,
        'gps_accuracy': locationData.accuracy,
        'gps_timestamp': locationData.timestamp.toIso8601String(),
        'bearing': bearing,
        'left_offset_m': leftOffsetM,
        'right_offset_m': rightOffsetM,
      };

      // Create multipart request
      final request = http.MultipartRequest('POST', Uri.parse(inferUrl));
      request.fields.addAll({
        'session_id': requestBody['session_id'] as String,
        'frame_number': requestBody['frame_number'].toString(),
        'gps_lat': requestBody['gps_lat'].toString(),
        'gps_lon': requestBody['gps_lon'].toString(),
        'gps_accuracy': requestBody['gps_accuracy'].toString(),
        'gps_timestamp': requestBody['gps_timestamp'] as String,
        'bearing': requestBody['bearing'].toString(),
        'left_offset_m': requestBody['left_offset_m'].toString(),
        'right_offset_m': requestBody['right_offset_m'].toString(),
      });
      
      // Add image file
      request.files.add(
        http.MultipartFile.fromBytes(
          'frame',
          imageBytes,
          filename: 'frame.jpg',
        ),
      );

      // Send with retry logic
      bool success = false;
      int retries = 2;
      
      for (int attempt = 0; attempt <= retries && !success; attempt++) {
        try {
          final streamedResponse = await request.send().timeout(const Duration(seconds: 3));
          final response = await http.Response.fromStream(streamedResponse);

          if (response.statusCode == 200) {
            success = true;
            _framesSent++;
            _consecutiveFailures = 0;
            
            // Parse detection results
            try {
              final responseData = jsonDecode(response.body);
              final frameNumberResponse = responseData['frame_number'] as int?;
              final detectionsList = responseData['detections'] as List?;
              
              if (detectionsList != null) {
                _latestDetections = detectionsList
                    .map((detectionJson) => Detection.fromJson(detectionJson))
                    .toList();
                
                _detectionsReceived += _latestDetections.length;
                
                // Store detections in DetectionStorageService
                // Save the image once per frame and link it to all detections from this frame
                if (_detectionStorage != null && _sessionManager != null && _latestDetections.isNotEmpty) {
                  // Save image once for this frame (all detections from this frame will reference it)
                  final imagePath = await _detectionStorage!.getOrSaveFrameImage(
                    image,
                    frameNumberResponse ?? frameNumber,
                    _sessionManager!.sessionId!,
                  );
                  
                  // Store all detections with the same image path
                  for (final detection in _latestDetections) {
                    await _detectionStorage!.addDetection(
                      sessionId: _sessionManager!.sessionId!,
                      objectType: detection.objectType,
                      confidence: detection.confidence,
                      bbox: detection.bbox,
                      objectLatitude: detection.objectLatitude,
                      objectLongitude: detection.objectLongitude,
                      imagePath: imagePath, // All detections from same frame link to same image
                    );
                  }
                }
              } else {
                _latestDetections = [];
              }
            } catch (e) {
              _latestDetections = [];
              debugPrint('Error parsing detection response: $e');
            }
            
            if (!_isConnected) {
              _isConnected = true;
              logService.addSuccess(l10n?.connected ?? 'Connected to backend');
            }
            
            notifyListeners();
          } else {
            if (attempt == retries) {
              _consecutiveFailures++;
              if (_consecutiveFailures % 5 == 0 || response.statusCode == 500) {
                final message = l10n?.backendStatus(response.statusCode) ?? 'Backend returned status: ${response.statusCode}';
                logService.addWarning(message);
              }
            }
          }
        } catch (e) {
          if (attempt < retries) {
            await Future.delayed(Duration(milliseconds: 100 * (attempt + 1)));
            continue;
          } else {
            _consecutiveFailures++;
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
      
      if (_consecutiveFailures >= maxConsecutiveFailures && _isConnected) {
        _isConnected = false;
        logService.addWarning(l10n?.connectionLost ?? 'Connection lost. Check backend server.');
        notifyListeners();
      }
    } catch (e) {
      final errorMsg = e.toString().toLowerCase();
      final isCameraBusy = errorMsg.contains('previous capture') || 
                          errorMsg.contains('not returned yet') ||
                          errorMsg.contains('camera exception');
      
      if (!isCameraBusy && _framesSent % 30 == 0) {
        logService.addError('${l10n?.cameraCaptureFailed ?? 'Failed to capture frame'}: $e');
      }
    } finally {
      _isRequestInFlight = false;
    }
  }

  Future<void> disposeCamera(LogService logService, AppLocalizations? l10n) async {
    await stopStreaming(logService, l10n);
    await _cameraController?.dispose();
    _cameraController = null;
    notifyListeners();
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
