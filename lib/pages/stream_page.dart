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
    
    // Initialize location service
    await locationService.initialize();
    if (locationService.isInitialized) {
      await locationService.startListening();
      logService.addInfo('Location service started');
    } else {
      logService.addWarning('Location service not available');
    }
    
    // Initialize sensor service
    await sensorService.startListening();
    if (sensorService.isListening) {
      logService.addInfo('Sensor service started');
    } else {
      logService.addWarning('Sensor service not available');
    }
    
    // Initialize LiDAR service
    final lidarAvailable = await lidarService.isLidarAvailable();
    if (lidarAvailable) {
      final started = await lidarService.startSession();
      if (started) {
        logService.addInfo('LiDAR service started');
      } else {
        logService.addWarning('LiDAR service failed to start');
      }
    } else {
      logService.addInfo('LiDAR not available on this device');
    }
    
    await streamService.initializeCamera(logService, l10n);
    
    if (mounted) {
      setState(() {
        _isInitialized = streamService.cameraController != null &&
            streamService.cameraController!.value.isInitialized;
        _cameraError = !_isInitialized && streamService.cameraController == null;
        // Reset retrying flag if initialization completed (success or failure)
        _isRetrying = false;
      });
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
          
          // Status Panel
          Container(
            padding: const EdgeInsets.all(16.0),
            color: Colors.grey[200],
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


