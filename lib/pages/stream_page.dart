import 'package:flutter/material.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../services/stream_service.dart';
import '../services/log_service.dart';
import '../services/location_service.dart';
import '../services/sensor_service.dart';
import '../services/lidar_service.dart';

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
  bool _statusPanelExpanded = false; // Status panel collapsed by default

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Don't access context here - wait for didChangeDependencies
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // When app resumes (e.g., after permission dialog closes), retry camera initialization
    if (state == AppLifecycleState.resumed && !_isInitialized && !_isRetrying) {
      // Reset error state and retry initialization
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
    
    // Start continuous health checking to show connection status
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
    final lidarService = Provider.of<LidarService>(context, listen: false);
    final l10n = AppLocalizations.of(context);
    
    try {
      logService.addInfo('Starting camera initialization...');
      
      // Initialize camera FIRST (most important)
      await streamService.initializeCamera(logService, l10n);
      
      // Update state immediately after camera init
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
      
      // Initialize other services in parallel (non-blocking)
      // Wrap all in try-catch to prevent crashes
      try {
        // Location service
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
      
      try {
        // Sensor service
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
      
      try {
        // LiDAR service (with timeout to prevent blocking)
        // This will fail gracefully if platform channel not registered
        lidarService.isLidarAvailable().timeout(
          const Duration(milliseconds: 500),
          onTimeout: () => false,
        ).then((lidarAvailable) {
          if (lidarAvailable) {
            lidarService.startSession().timeout(
              const Duration(milliseconds: 500),
              onTimeout: () => false,
            ).then((started) {
              if (started) {
                logService.addInfo('LiDAR service started');
              }
            }).catchError((e) {
              // Silently ignore - LiDAR is optional
            });
          }
        }).catchError((e) {
          // Silently ignore LiDAR errors - it's optional and may not be set up
        });
      } catch (e) {
        // Silently ignore - LiDAR is optional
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final locationService = Provider.of<LocationService>(context, listen: false);
    final sensorService = Provider.of<SensorService>(context, listen: false);
    final lidarService = Provider.of<LidarService>(context, listen: false);
    
    // Stop services
    streamService.stopStreaming(logService, null);
    streamService.stopHealthCheck();
    locationService.stopListening();
    sensorService.stopListening();
    lidarService.stopSession();
    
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
    final lidarService = Provider.of<LidarService>(context, listen: false);
    
    // Retry camera initialization if we're in error state and haven't retried recently
    // This handles cases where permission is granted but lifecycle doesn't change
    if (_cameraError && !_isInitialized && !_isRetrying && mounted) {
      final now = DateTime.now();
      // Only retry if we haven't retried in the last 2 seconds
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
                      // Detection overlays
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
          
          // Collapsible Status Panel
          Container(
            color: Colors.grey[200],
            child: Column(
              children: [
                // Header with toggle button
                InkWell(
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
                          _statusPanelExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                ),
                // Collapsible content
                if (_statusPanelExpanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStatusRow(
                          context,
                          l10n.connectionStatus,
                          streamService.isConnected ? l10n.connected : l10n.disconnected,
                          streamService.isConnected ? Colors.green : Colors.red,
                        ),
                        const SizedBox(height: 8),
                        _buildStatusRow(
                          context,
                          l10n.streamingStatus,
                          streamService.isStreaming ? l10n.active : l10n.inactive,
                          streamService.isStreaming ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        _buildStatusRow(
                          context,
                          l10n.framesSent,
                          '${streamService.framesSent}',
                          Colors.blue,
                        ),
                        const SizedBox(height: 8),
                        _buildStatusRow(
                          context,
                          'Detections',
                          '${streamService.latestDetections.length}',
                          streamService.latestDetections.isNotEmpty ? Colors.orange : Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 8),
                        // GPS Status
                        _buildGPSStatus(context, locationService),
                        const SizedBox(height: 8),
                        // LiDAR Status
                        _buildLidarStatus(context, lidarService),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          
          // Control Buttons
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isInitialized
                        ? () {
                            if (streamService.isStreaming) {
                              streamService.stopStreaming(logService, l10n);
                            } else {
                              streamService.startStreaming(logService, l10n);
                            }
                          }
                        : null,
                    icon: Icon(
                      streamService.isStreaming ? Icons.stop : Icons.play_arrow,
                    ),
                    label: Text(
                      streamService.isStreaming
                          ? l10n.stopStreaming
                          : l10n.startStreaming,
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: streamService.isStreaming
                          ? Colors.red
                          : Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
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
      status = 'Active';
      color = Colors.green;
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
              'Lat: ${location.latitude.toStringAsFixed(6)}\n'
              'Lon: ${location.longitude.toStringAsFixed(6)}\n'
              'Alt: ${location.altitude.toStringAsFixed(1)}m\n'
              'Accuracy: ±${location.accuracy.toStringAsFixed(1)}m',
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

  Widget _buildLidarStatus(BuildContext context, LidarService lidarService) {
    return FutureBuilder<bool>(
      future: lidarService.isLidarAvailable()
          .timeout(const Duration(milliseconds: 500), onTimeout: () => false),
      builder: (context, snapshot) {
        String status;
        Color color;
        String? note;
        
        if (snapshot.connectionState == ConnectionState.waiting) {
          status = 'Checking...';
          color = Colors.grey;
        } else if (snapshot.hasError) {
          status = 'Not Set Up';
          color = Colors.orange;
          note = 'Needs Xcode setup';
        } else if (snapshot.data == true) {
          status = 'Available';
          color = Colors.green;
        } else {
          status = 'Not Available';
          color = Colors.orange;
          note = 'Device may not support LiDAR';
        }
        
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusRow(
              context,
              'LiDAR Status',
              status,
              color,
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Text(
                  note,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                ),
              ),
            ],
          ],
        );
      },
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

      // Draw label background
      final labelText = '${detection.className} ${(detection.confidence * 100).toStringAsFixed(0)}%';
      final textSpan = TextSpan(text: labelText, style: textStyle);
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      // Position label above the box
      final labelY = (y1 - textPainter.height - 4).clamp(0.0, size.height - textPainter.height);
      
      // Draw label background rectangle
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

      // Draw label text
      textPainter.paint(canvas, Offset(x1 + 4, labelY + 2));
    }
  }

  @override
  bool shouldRepaint(DetectionPainter oldDelegate) {
    return oldDelegate.detections.length != detections.length ||
        oldDelegate.detections != detections;
  }
}


