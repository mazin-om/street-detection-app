import 'dart:async';
import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:street_detection/l10n/app_localizations.dart';
import 'log_service.dart';

class StreamService extends ChangeNotifier {
  CameraController? _cameraController;
  bool _isStreaming = false;
  bool _isConnected = false;
  int _framesSent = 0;
  Timer? _streamTimer;
  
  // Backend URL - change this to your backend endpoint
  static const String backendUrl = 'http://localhost:8000/api/stream';
  
  CameraController? get cameraController => _cameraController;
  bool get isStreaming => _isStreaming;
  bool get isConnected => _isConnected;
  int get framesSent => _framesSent;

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
      logService.addSuccess(l10n?.cameraConfigured ?? 'Camera initialized successfully');
      notifyListeners();
    } catch (e) {
      // Check if error is about no cameras available
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('camera') && (errorString.contains('not available') || errorString.contains('no cameras'))) {
        final errorMsg = l10n?.cameraNotAvailableSimulator ?? 'No cameras available. Use a physical device for camera testing.';
        logService.addError(errorMsg);
      } else {
        logService.addError('${l10n?.cameraInitFailed ?? 'Failed to initialize camera'}: $e');
      }
    }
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
      _isStreaming = true;
      _framesSent = 0;
      notifyListeners();

      // Send frames periodically (e.g., 5 frames per second)
      _streamTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
        _sendFrame(logService, l10n);
      });

      logService.addSuccess(l10n?.streamingStarted ?? 'Streaming started');
    } catch (e) {
      _isStreaming = false;
      logService.addError('${l10n?.streamingFailed ?? 'Failed to start streaming'}: $e');
      notifyListeners();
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
  }

  Future<void> _sendFrame(LogService logService, AppLocalizations? l10n) async {
    if (!_isStreaming || _cameraController == null) return;

    try {
      final image = await _cameraController!.takePicture();
      final imageBytes = await image.readAsBytes();
      
      // Convert image to base64 for sending
      final base64Image = base64Encode(imageBytes);

      // Send to backend (HTTP POST for now, can be upgraded to WebSocket)
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'frame': base64Image,
          'timestamp': DateTime.now().toIso8601String(),
          'format': 'jpeg',
        }),
      ).timeout(const Duration(seconds: 2));

      if (response.statusCode == 200) {
        _framesSent++;
        _isConnected = true;
        if (_framesSent % 30 == 0) {
          // Log every 30 frames to avoid spam
          final message = l10n?.frameSent(_framesSent) ?? 'Frame sent successfully (Total: $_framesSent)';
          logService.addInfo(message);
        }
        notifyListeners();
      } else {
        _isConnected = false;
        final message = l10n?.backendStatus(response.statusCode) ?? 'Backend returned status: ${response.statusCode}';
        logService.addWarning(message);
        notifyListeners();
      }

      // Clean up the temporary image file (optional - system will clean up temp files)
      // Note: XFile doesn't have delete() method, temp files are auto-cleaned
    } catch (e) {
      _isConnected = false;
      if (_framesSent % 30 == 0) {
        logService.addError('${l10n?.sendFrameFailed ?? 'Failed to send frame'}: $e');
      }
      notifyListeners();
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
    _streamTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }
}


