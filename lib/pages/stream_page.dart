import 'package:flutter/material.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../services/stream_service.dart';
import '../services/log_service.dart';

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
    final l10n = AppLocalizations.of(context);
    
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
    // Don't access context in dispose - use a default message or null
    streamService.stopStreaming(logService, null);
    // Stop health checking when leaving the page
    streamService.stopHealthCheck();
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
          // Camera Preview
          Expanded(
            flex: 3,
            child: _isInitialized && streamService.cameraController != null
                ? CameraPreview(streamService.cameraController!)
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


