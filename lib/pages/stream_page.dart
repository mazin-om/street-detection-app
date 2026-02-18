import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../services/stream_service.dart';
import '../services/log_service.dart';
import '../services/location_service.dart';
import '../services/sensor_service.dart';
import '../services/session_manager.dart';
import '../services/detection_storage_service.dart';
import '../services/sessions_service.dart';
import 'dart:io';

class StreamPage extends StatefulWidget {
  const StreamPage({super.key});

  @override
  State<StreamPage> createState() => _StreamPageState();
}

class _StreamPageState extends State<StreamPage> with WidgetsBindingObserver {
  bool _isInitialized = false;
  bool _cameraError = false;
  bool _isRetrying = false;
  DateTime? _lastRetryAttempt;
  bool _statusPanelExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Lock streaming page to portrait only
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && !_isInitialized && !_isRetrying) {
      setState(() {
        _cameraError = false;
        _isRetrying = true;
      });
      _initializeCamera().then((_) {
        if (mounted) {
          setState(() {
            _isRetrying = false;
          });
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);
    
    streamService.startHealthCheck(logService, l10n);
    
    if (!_isInitialized && !_cameraError) {
      _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final locationService = Provider.of<LocationService>(context, listen: false);
    final sensorService = Provider.of<SensorService>(context, listen: false);
    final l10n = AppLocalizations.of(context);
    
    try {
      logService.addInfo('Starting camera initialization...');
      
      await streamService.initializeCamera(logService, l10n);
      
      if (mounted) {
        final isInitialized = streamService.cameraController != null &&
            streamService.cameraController!.value.isInitialized;
        
        setState(() {
          _isInitialized = isInitialized;
          _cameraError = !isInitialized;
          _isRetrying = false;
        });
        
        if (isInitialized) {
          logService.addSuccess('Camera ready!');
        } else {
          logService.addError('Camera initialization failed');
        }
      }
      
      // Initialize location service
      try {
        locationService.initialize().then((_) {
          if (locationService.isInitialized) {
            locationService.startListening().then((_) {
              logService.addInfo('Location service started');
            }).catchError((e) {
              logService.addWarning('Location listening error: $e');
            });
          } else {
            logService.addWarning('Location service not available');
          }
        }).catchError((e) {
          logService.addWarning('Location service error: $e');
        });
      } catch (e) {
        logService.addWarning('Location service init error: $e');
      }
      
      // Initialize sensor service
      try {
        sensorService.startListening().then((_) {
          if (sensorService.isListening) {
            logService.addInfo('Sensor service started');
          } else {
            logService.addWarning('Sensor service not available');
          }
        }).catchError((e) {
          logService.addWarning('Sensor service error: $e');
        });
      } catch (e) {
        logService.addWarning('Sensor service init error: $e');
      }
      
    } catch (e, stackTrace) {
      logService.addError('Camera initialization error: $e');
      if (mounted) {
        setState(() {
          _isInitialized = false;
          _cameraError = true;
          _isRetrying = false;
        });
      }
    }
  }

  Future<void> _startSession() async {
    final sessionManager = Provider.of<SessionManager>(context, listen: false);
    final detectionStorage = Provider.of<DetectionStorageService>(context, listen: false);
    final sessionsService = Provider.of<SessionsService>(context, listen: false);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);
    
    // Clear dedup buffer and detections
    detectionStorage.clearDetections();
    
    // Start session
    sessionManager.startSession();
    
    // Add session to SessionsService
    if (sessionManager.sessionId != null && sessionManager.sessionStartTime != null) {
      sessionsService.addOrUpdateSession(
        SessionInfo(
          sessionId: sessionManager.sessionId!,
          startTime: sessionManager.sessionStartTime!,
          isActive: true,
        ),
      );
    }
    
    // Automatically start streaming when session starts
    await streamService.startStreaming(logService, l10n);
    
    logService.addSuccess('Session started: ${sessionManager.sessionId}');
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${l10n?.sessionStarted ?? 'Session started and streaming'}: ${sessionManager.sessionId?.substring(0, 8)}...'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _stopAndSaveSession() async {
    final sessionManager = Provider.of<SessionManager>(context, listen: false);
    final detectionStorage = Provider.of<DetectionStorageService>(context, listen: false);
    final sessionsService = Provider.of<SessionsService>(context, listen: false);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);
    
    if (!sessionManager.isSessionActive) {
      logService.addWarning('No active session to stop');
      return;
    }
    
    // Stop streaming first (this will also clear detections)
    await streamService.stopStreaming(logService, l10n);
    
    // Save session to file FIRST
    String? filePath;
    if (sessionManager.sessionId != null && sessionManager.sessionStartTime != null) {
      filePath = await detectionStorage.saveSessionToFile(
        sessionManager.sessionId!,
        sessionManager.sessionStartTime!,
      );
      
      if (filePath != null) {
        // Verify file exists and is readable
        final file = File(filePath);
        try {
          if (await file.exists()) {
            // Try to read a small portion to verify it's accessible
            await file.openRead(0, 1).first;
            logService.addSuccess('Session saved to: ${_getFileName(filePath)}');
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('✅ ${l10n?.sessionSavedSuccessfully ?? 'Session saved successfully'}'),
                  duration: const Duration(seconds: 3),
                  action: SnackBarAction(
                    label: l10n?.ok ?? 'OK',
                    onPressed: () {},
                  ),
                ),
              );
            }
          } else {
            logService.addError('File was not created: $filePath');
            filePath = null; // Don't save invalid path
          }
        } catch (e) {
          logService.addError('File exists but cannot be accessed: $e');
          filePath = null; // Don't save invalid path
        }
      } else {
        logService.addError('Failed to save session file');
      }
    }
    
    // Update session in SessionsService with final stats and file path
    if (sessionManager.sessionId != null) {
      // Update stats first
      sessionsService.updateSessionStats(
        sessionId: sessionManager.sessionId!,
        framesAnalyzed: streamService.framesAnalyzed,
        framesSent: streamService.framesSent,
        detectionsReceived: streamService.detectionsReceived,
        detectionsSaved: detectionStorage.acceptedCount,
        duplicatesFiltered: 0,
      );
      
      // Then end session with file path (only if file was successfully saved)
      sessionsService.endSession(
        sessionManager.sessionId!,
        filePath: filePath, // Will be null if save failed
      );
    }
    
    // Stop session
    sessionManager.stopSession();
    
    // Clear detections from camera view
    streamService.clearDetections();
    
    logService.addInfo('Session stopped');
  }

  String _getFileName(String filePath) {
    final parts = filePath.split('/');
    return parts.isNotEmpty ? parts.last : filePath;
  }

  @override
  void dispose() {
    // Restore all orientations when leaving this page
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    WidgetsBinding.instance.removeObserver(this);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final locationService = Provider.of<LocationService>(context, listen: false);
    final sensorService = Provider.of<SensorService>(context, listen: false);
    
    streamService.stopStreaming(logService, null);
    streamService.stopHealthCheck();
    locationService.stopListening();
    sensorService.stopListening();
    
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final streamService = Provider.of<StreamService>(context);
    final logService = Provider.of<LogService>(context);
    final locationService = Provider.of<LocationService>(context);
    final sessionManager = Provider.of<SessionManager>(context);
    final detectionStorage = Provider.of<DetectionStorageService>(context);
    final sessionsService = Provider.of<SessionsService>(context);
    
    // Periodically update session stats if active
    if (sessionManager.isSessionActive && sessionManager.sessionId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        sessionsService.updateSessionStats(
          sessionId: sessionManager.sessionId!,
          framesAnalyzed: streamService.framesAnalyzed,
          framesSent: streamService.framesSent,
          detectionsReceived: streamService.detectionsReceived,
          detectionsSaved: detectionStorage.acceptedCount,
          duplicatesFiltered: 0,
        );
      });
    }

    if (_cameraError && !_isInitialized && !_isRetrying && mounted) {
      final now = DateTime.now();
      if (_lastRetryAttempt == null || 
          now.difference(_lastRetryAttempt!).inSeconds >= 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _cameraError && !_isInitialized && !_isRetrying) {
            setState(() {
              _cameraError = false;
              _isRetrying = true;
              _lastRetryAttempt = DateTime.now();
            });
            _initializeCamera().then((_) {
              if (mounted) {
                setState(() {
                  _isRetrying = false;
                });
              }
            });
          }
        });
      }
    }

    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.stream),
        toolbarHeight: isLandscape ? 40 : null, // Compact header in landscape
      ),
      body: isLandscape
          ? _buildLandscapeLayout(context, l10n, streamService, logService, locationService, sessionManager, detectionStorage)
          : _buildPortraitLayout(context, l10n, streamService, logService, locationService, sessionManager, detectionStorage),
    );
  }

  /// Camera preview widget with proper aspect ratio (no stretching)
  Widget _buildCameraPreview(BuildContext context, StreamService streamService, AppLocalizations l10n) {
    if (_isInitialized && streamService.cameraController != null) {
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: streamService.cameraController!.value.previewSize?.height ?? 1,
                height: streamService.cameraController!.value.previewSize?.width ?? 1,
                child: CameraPreview(streamService.cameraController!),
              ),
            ),
            _DetectionOverlay(detections: streamService.latestDetections),
          ],
        ),
      );
    } else if (_cameraError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.videocam_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                l10n.cameraNotAvailableSimulator,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      return const Center(child: CircularProgressIndicator());
    }
  }

  /// Control button (Start / Stop+Save)
  Widget _buildControlButton(BuildContext context, AppLocalizations l10n, SessionManager sessionManager, {bool compact = false}) {
    if (!_isInitialized) return const SizedBox.shrink();

    if (!sessionManager.isSessionActive) {
      return ElevatedButton.icon(
        onPressed: _startSession,
        icon: const Icon(Icons.play_arrow),
        label: Text(l10n.startSession ?? 'Start Session'),
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 16),
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          minimumSize: Size(compact ? 0 : double.infinity, compact ? 40 : 50),
        ),
      );
    } else {
      return ElevatedButton.icon(
        onPressed: _stopAndSaveSession,
        icon: const Icon(Icons.stop),
        label: Text(l10n.stopSave ?? 'Stop + Save'),
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 16),
          backgroundColor: Colors.red,
          foregroundColor: Colors.white,
          minimumSize: Size(compact ? 0 : double.infinity, compact ? 40 : 50),
        ),
      );
    }
  }

  /// Status panel content (shared between portrait and landscape)
  Widget _buildStatusContent(
    BuildContext context,
    StreamService streamService,
    LocationService locationService,
    SessionManager sessionManager,
    DetectionStorageService detectionStorage,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusRow(context, 'Session',
          sessionManager.isSessionActive
              ? 'Active (${sessionManager.sessionId?.substring(0, 8)}...)'
              : 'Not Active',
          sessionManager.isSessionActive ? Colors.green : Colors.grey,
        ),
        const SizedBox(height: 8),
        _buildStatusRow(context, 'Jetson',
          streamService.isConnected ? 'Connected' : 'Disconnected',
          streamService.isConnected ? Colors.green : Colors.red,
        ),
        const SizedBox(height: 8),
        _buildStatusRow(context, 'Streaming',
          streamService.isStreaming ? 'Active' : 'Inactive',
          streamService.isStreaming ? Colors.green : Colors.grey,
        ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        _buildStatusRow(context, 'Frames Analyzed', '${streamService.framesAnalyzed}', Colors.blue),
        const SizedBox(height: 4),
        _buildStatusRow(context, 'Frames Sent', '${streamService.framesSent}', Colors.blue),
        const SizedBox(height: 4),
        _buildStatusRow(context, 'Detections Received', '${streamService.detectionsReceived}', Colors.orange),
        const SizedBox(height: 4),
        _buildStatusRow(context, 'Detections Saved', '${detectionStorage.acceptedCount}', Colors.green),
        const SizedBox(height: 4),
        _buildStatusRow(context, 'Duplicates Filtered', '0', Colors.grey),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        _buildGPSStatus(context, locationService),
      ],
    );
  }

  // ──────────────────── PORTRAIT LAYOUT ────────────────────
  Widget _buildPortraitLayout(
    BuildContext context,
    AppLocalizations l10n,
    StreamService streamService,
    LogService logService,
    LocationService locationService,
    SessionManager sessionManager,
    DetectionStorageService detectionStorage,
  ) {
    return Column(
      children: [
        // Camera Preview
        Expanded(
          flex: 3,
          child: _buildCameraPreview(context, streamService, l10n),
        ),
        // Status Panel
        Container(
          color: Colors.grey[200],
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildStatusPanelHeader(context),
              if (_statusPanelExpanded)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                    child: _buildStatusContent(context, streamService, locationService, sessionManager, detectionStorage),
                  ),
                ),
            ],
          ),
        ),
        // Control Button
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: _buildControlButton(context, l10n, sessionManager),
        ),
      ],
    );
  }

  // ──────────────────── LANDSCAPE LAYOUT ────────────────────
  Widget _buildLandscapeLayout(
    BuildContext context,
    AppLocalizations l10n,
    StreamService streamService,
    LogService logService,
    LocationService locationService,
    SessionManager sessionManager,
    DetectionStorageService detectionStorage,
  ) {
    return Row(
      children: [
        // Camera Preview — takes most of the width
        Expanded(
          flex: 3,
          child: _buildCameraPreview(context, streamService, l10n),
        ),
        // Right side panel: status + controls
        SizedBox(
          width: 260,
          child: Container(
            color: Colors.grey[200],
            child: Column(
              children: [
                _buildStatusPanelHeader(context),
                if (_statusPanelExpanded)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12.0, 0, 12.0, 8.0),
                      child: _buildStatusContent(context, streamService, locationService, sessionManager, detectionStorage),
                    ),
                  ),
                if (!_statusPanelExpanded) const Spacer(),
                // Control button at bottom of side panel
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: _buildControlButton(context, l10n, sessionManager, compact: true),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Collapsible status panel header (shared)
  Widget _buildStatusPanelHeader(BuildContext context) {
    return InkWell(
      onTap: () {
        setState(() {
          _statusPanelExpanded = !_statusPanelExpanded;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Status',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Icon(
              _statusPanelExpanded ? Icons.expand_less : Icons.expand_more,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color, width: 1),
          ),
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildGPSStatus(BuildContext context, LocationService locationService) {
    final isInitialized = locationService.isInitialized;
    final isListening = locationService.isListening;
    final location = locationService.currentLocation;
    
    String status;
    Color color;
    String? accuracyText;
    
    if (!isInitialized) {
      status = 'Not Initialized';
      color = Colors.grey;
    } else if (!isListening) {
      status = 'Not Listening';
      color = Colors.orange;
    } else if (location == null) {
      status = 'No Location';
      color = Colors.orange;
    } else {
      final accuracy = location.accuracy;
      accuracyText = '±${accuracy.toStringAsFixed(1)}m';
      
      if (accuracy < 10.0) {
        status = 'Excellent ($accuracyText)';
        color = Colors.green;
      } else if (accuracy <= 30.0) {
        status = 'Good ($accuracyText)';
        color = Colors.orange;
      } else {
        status = 'Poor ($accuracyText)';
        color = Colors.red;
      }
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusRow(
          context,
          'GPS Status',
          status,
          color,
        ),
        if (location != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(
              'Lat: ${location.latitude.toStringAsFixed(10)}\n'
              'Lon: ${location.longitude.toStringAsFixed(10)}\n'
              'Alt: ${location.altitude.toStringAsFixed(1)}m',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: Colors.grey[700],
                  ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Widget that rebuilds when detections change
class _DetectionOverlay extends StatelessWidget {
  final List<Detection> detections;
  
  const _DetectionOverlay({required this.detections});
  
  @override
  Widget build(BuildContext context) {
    // Use key based on detections length to force rebuild when cleared
    // When detections are cleared (length becomes 0), the key changes and widget rebuilds
    return CustomPaint(
      key: ValueKey('detections_${detections.length}'),
      painter: DetectionPainter(detections: detections),
      child: Container(),
    );
  }
}

/// Custom painter to draw detection bounding boxes and labels
class DetectionPainter extends CustomPainter {
  final List<Detection> detections;

  DetectionPainter({required this.detections});

  @override
  void paint(Canvas canvas, Size size) {
    if (detections.isEmpty) return;

    final paint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final textStyle = TextStyle(
      color: Colors.green,
      fontSize: 14,
      fontWeight: FontWeight.bold,
      shadows: [
        Shadow(
          offset: const Offset(1, 1),
          blurRadius: 2,
          color: Colors.black.withOpacity(0.8),
        ),
      ],
    );

    for (final detection in detections) {
      // Convert normalized coordinates to screen coordinates
      final x1 = detection.bbox[0] * size.width;
      final y1 = detection.bbox[1] * size.height;
      final x2 = detection.bbox[2] * size.width;
      final y2 = detection.bbox[3] * size.height;

      // Draw bounding box
      final rect = Rect.fromLTRB(x1, y1, x2, y2);
      canvas.drawRect(rect, paint);

      // Draw label
      final labelText = '${detection.objectType} ${(detection.confidence * 100).toStringAsFixed(0)}%';
      final textSpan = TextSpan(text: labelText, style: textStyle);
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final labelY = (y1 - textPainter.height - 4).clamp(0.0, size.height - textPainter.height);
      
      final labelRect = Rect.fromLTWH(
        x1,
        labelY,
        textPainter.width + 8,
        textPainter.height + 4,
      );
      final labelPaint = Paint()
        ..color = Colors.green.withOpacity(0.7)
        ..style = PaintingStyle.fill;
      canvas.drawRect(labelRect, labelPaint);

      textPainter.paint(canvas, Offset(x1 + 4, labelY + 2));
    }
  }

  @override
  bool shouldRepaint(DetectionPainter oldDelegate) {
    final shouldRepaint = oldDelegate.detections.length != detections.length ||
        oldDelegate.detections != detections;
    if (shouldRepaint) {
      debugPrint('DetectionPainter: shouldRepaint=true (old: ${oldDelegate.detections.length}, new: ${detections.length})');
    }
    return shouldRepaint;
  }
}
