import 'package:flutter/material.dart';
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
  bool _offsetControlsExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    detectionStorage.clearDedupBuffer();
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
          content: Text('Session started and streaming: ${sessionManager.sessionId?.substring(0, 8)}...'),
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
    
    // Stop streaming first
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
                  content: Text('✅ Session saved successfully'),
                  duration: const Duration(seconds: 3),
                  action: SnackBarAction(
                    label: 'OK',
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
        duplicatesFiltered: detectionStorage.duplicatesFiltered,
      );
      
      // Then end session with file path (only if file was successfully saved)
      sessionsService.endSession(
        sessionManager.sessionId!,
        filePath: filePath, // Will be null if save failed
      );
    }
    
    // Stop session
    sessionManager.stopSession();
    logService.addInfo('Session stopped');
  }

  String _getFileName(String filePath) {
    final parts = filePath.split('/');
    return parts.isNotEmpty ? parts.last : filePath;
  }

  @override
  void dispose() {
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
          duplicatesFiltered: detectionStorage.duplicatesFiltered,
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.stream),
      ),
      body: Column(
        children: [
          // Camera Preview with Detection Overlays
          Expanded(
            flex: 3,
            child: _isInitialized && streamService.cameraController != null
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      CameraPreview(streamService.cameraController!),
                      CustomPaint(
                        painter: DetectionPainter(
                          detections: streamService.latestDetections,
                        ),
                        child: Container(),
                      ),
                    ],
                  )
                : _cameraError
                    ? Center(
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
                      )
                    : const Center(
                        child: CircularProgressIndicator(),
                      ),
          ),
          
          // Status Panel - Scrollable with max height
          Container(
            color: Colors.grey[200],
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.4, // Max 40% of screen
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with toggle
                InkWell(
                  onTap: () {
                    setState(() {
                      if (_statusPanelExpanded) {
                        _statusPanelExpanded = false;
                      } else {
                        _statusPanelExpanded = true;
                        _offsetControlsExpanded = false; // Collapse the other panel
                      }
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
                          _statusPanelExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_statusPanelExpanded)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        // Session Status
                        _buildStatusRow(
                          context,
                          'Session',
                          sessionManager.isSessionActive 
                              ? 'Active (${sessionManager.sessionId?.substring(0, 8)}...)'
                              : 'Not Active',
                          sessionManager.isSessionActive ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        // Jetson Status
                        _buildStatusRow(
                          context,
                          'Jetson',
                          streamService.isConnected ? 'Connected' : 'Disconnected',
                          streamService.isConnected ? Colors.green : Colors.red,
                        ),
                        const SizedBox(height: 8),
                        // Streaming Status
                        _buildStatusRow(
                          context,
                          'Streaming',
                          streamService.isStreaming ? 'Active' : 'Inactive',
                          streamService.isStreaming ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 8),
                        // Counters
                        _buildStatusRow(
                          context,
                          'Frames Analyzed',
                          '${streamService.framesAnalyzed}',
                          Colors.blue,
                        ),
                        const SizedBox(height: 4),
                        _buildStatusRow(
                          context,
                          'Frames Sent',
                          '${streamService.framesSent}',
                          Colors.blue,
                        ),
                        const SizedBox(height: 4),
                        _buildStatusRow(
                          context,
                          'Detections Received',
                          '${streamService.detectionsReceived}',
                          Colors.orange,
                        ),
                        const SizedBox(height: 4),
                        _buildStatusRow(
                          context,
                          'Detections Saved',
                          '${detectionStorage.acceptedCount}',
                          Colors.green,
                        ),
                        const SizedBox(height: 4),
                        _buildStatusRow(
                          context,
                          'Duplicates Filtered',
                          '${detectionStorage.duplicatesFiltered}',
                          Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 8),
                          // GPS Status with accuracy badge
                          _buildGPSStatus(context, locationService),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          // Spatial Offset Controls - Scrollable with max height
          Container(
            color: Colors.grey[100],
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.35, // Max 35% of screen
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      if (_offsetControlsExpanded) {
                        _offsetControlsExpanded = false;
                      } else {
                        _offsetControlsExpanded = true;
                        _statusPanelExpanded = false; // Collapse the other panel
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Spatial Offset',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        Icon(
                          _offsetControlsExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_offsetControlsExpanded)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                          // Distance slider with explanation
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Distance from Road: '),
                                    Slider(
                                      value: streamService.distanceFromRoad,
                                      min: 0.0,
                                      max: 10.0,
                                      divisions: 20,
                                      label: '${streamService.distanceFromRoad.toStringAsFixed(1)}m',
                                      onChanged: (value) {
                                        streamService.setDistanceFromRoad(value);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              Text('${streamService.distanceFromRoad.toStringAsFixed(1)}m'),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Side toggle with explanation
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Side: '),
                                    const SizedBox(height: 4),
                                    ToggleButtons(
                                      isSelected: [
                                        streamService.side == 'left',
                                        streamService.side == 'right',
                                      ],
                                      onPressed: (index) {
                                        streamService.setSide(index == 0 ? 'left' : 'right');
                                      },
                                      children: const [
                                        Text('Left'),
                                        Text('Right'),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Bearing source with explanation
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Bearing Source: '),
                                    const SizedBox(height: 4),
                                    DropdownButton<String>(
                                      value: streamService.bearingSource,
                                      isExpanded: true,
                                      items: const [
                                        DropdownMenuItem(value: 'gps', child: Text('GPS Heading')),
                                        DropdownMenuItem(value: 'compass', child: Text('Compass')),
                                        DropdownMenuItem(value: 'manual', child: Text('Manual')),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) {
                                          streamService.setBearingSource(value);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (streamService.bearingSource == 'manual')
                            Padding(
                              padding: const EdgeInsets.only(top: 12.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Manual Bearing (0-360°): '),
                                        Slider(
                                          value: streamService.manualBearing ?? 0.0,
                                          min: 0.0,
                                          max: 360.0,
                                          divisions: 72,
                                          label: '${(streamService.manualBearing ?? 0.0).toStringAsFixed(0)}°',
                                          onChanged: (value) {
                                            streamService.setManualBearing(value);
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text('${(streamService.manualBearing ?? 0.0).toStringAsFixed(0)}°'),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          // Control Buttons
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: _isInitialized
                ? (!sessionManager.isSessionActive
                    ? ElevatedButton.icon(
                        onPressed: _startSession,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start Session'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: _stopAndSaveSession,
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop + Save'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                        ),
                      ))
                : const SizedBox.shrink(),
          ),
        ],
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
              'Lat: ${location.latitude.toStringAsFixed(5)}\n'
              'Lon: ${location.longitude.toStringAsFixed(5)}\n'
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
    return oldDelegate.detections.length != detections.length ||
        oldDelegate.detections != detections;
  }
}
