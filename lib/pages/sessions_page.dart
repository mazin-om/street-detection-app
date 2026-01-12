import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'dart:io';
import '../services/sessions_service.dart';
import '../services/session_manager.dart';
import '../services/stream_service.dart';
import '../services/detection_storage_service.dart';

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  String? _selectedSessionId;
  Map<String, dynamic>? _sessionData;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sessionsService = Provider.of<SessionsService>(context);
    final sessionManager = Provider.of<SessionManager>(context);
    final streamService = Provider.of<StreamService>(context);
    final detectionStorage = Provider.of<DetectionStorageService>(context);

    // Update current session stats if active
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sessions'),
        actions: [
          if (sessionsService.sessions.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Clear All Sessions'),
                    content: const Text('Are you sure you want to delete all session history?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: TextButton.styleFrom(foregroundColor: Colors.red),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await sessionsService.clearAllSessions();
                }
              },
              tooltip: 'Clear all sessions',
            ),
        ],
      ),
      body: sessionsService.sessions.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No sessions yet',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.grey[600],
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start a session in the Stream page to see it here',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[500],
                        ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: sessionsService.sessions.length,
              padding: const EdgeInsets.all(8),
              itemBuilder: (context, index) {
                final session = sessionsService.sessions[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ExpansionTile(
                    leading: Icon(
                      session.isActive ? Icons.play_circle_filled : Icons.check_circle,
                      color: session.isActive ? Colors.green : Colors.grey,
                    ),
                    title: Text(
                      'Session ${session.sessionId.substring(0, 8)}...',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${_formatDateTime(session.startTime)} • ${session.durationString}',
                    ),
                    trailing: session.isActive
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green),
                            ),
                            child: const Text(
                              'Active',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : null,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildStatRow('Session ID', '${session.sessionId.substring(0, 8)}...${session.sessionId.substring(session.sessionId.length - 4)}', Colors.blue),
                            const Divider(),
                            _buildStatRow('Start Time', _formatDateTime(session.startTime), Colors.grey[700]!),
                            if (session.endTime != null)
                              _buildStatRow('End Time', _formatDateTime(session.endTime!), Colors.grey[700]!),
                            _buildStatRow('Duration', session.durationString, Colors.grey[700]!),
                            const Divider(),
                            _buildStatRow('Frames Analyzed', '${session.framesAnalyzed}', Colors.blue),
                            _buildStatRow('Frames Sent', '${session.framesSent}', Colors.blue),
                            _buildStatRow('Detections Received', '${session.detectionsReceived}', Colors.orange),
                            _buildStatRow('Detections Saved', '${session.detectionsSaved}', Colors.green),
                            _buildStatRow('Duplicates Filtered', '${session.duplicatesFiltered}', Colors.grey),
                            if (session.filePath != null) ...[
                              const Divider(),
                              _buildStatRow('File', _getFileName(session.filePath!), Colors.grey[700]!),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: () => _loadSessionData(context, session.filePath!),
                                icon: const Icon(Icons.visibility),
                                label: const Text('View Detection Data'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildStatRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 200), // Limit width for file paths
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: valueColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: valueColor, width: 1),
              ),
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: valueColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getFileName(String filePath) {
    final parts = filePath.split('/');
    return parts.isNotEmpty ? parts.last : filePath;
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}:${dateTime.second.toString().padLeft(2, '0')}';
  }

  Future<void> _loadSessionData(BuildContext context, String filePath) async {
    try {
      final file = File(filePath);
      
      // Debug: Print file path for troubleshooting
      debugPrint('Attempting to load session file from: $filePath');
      debugPrint('File exists: ${await file.exists()}');
      
      if (await file.exists()) {
        try {
          final content = await file.readAsString();
          final data = jsonDecode(content) as Map<String, dynamic>;
          final detections = data['detections'] as List<dynamic>? ?? [];
          
          if (mounted) {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.9,
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Detections',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(),
                    Text(
                      'Total: ${detections.length} detections',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: detections.isEmpty
                          ? Center(
                              child: Text(
                                'No detections in this session',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: detections.length,
                              itemBuilder: (context, index) {
                                final detection = detections[index] as Map<String, dynamic>;
                                final objectType = detection['object_type'] as String? ?? 'unknown';
                                final confidence = (detection['confidence'] as num?)?.toDouble() ?? 0.0;
                                final gps = detection['gps'] as Map<String, dynamic>?;
                                final lat = gps?['latitude'] as num?;
                                final lon = gps?['longitude'] as num?;
                                
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: Colors.blue.withOpacity(0.2),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(color: Colors.blue, width: 1),
                                              ),
                                              child: Text(
                                                objectType,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: Colors.green.withOpacity(0.2),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(color: Colors.green, width: 1),
                                              ),
                                              child: Text(
                                                '${(confidence * 100).toStringAsFixed(0)}%',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (lat != null && lon != null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'GPS: ${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
                                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        } catch (e) {
          debugPrint('Error reading/parsing file: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error reading session file: $e')),
            );
          }
        }
      } else {
        debugPrint('File does not exist at path: $filePath');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Session file not found at:\n${_getFileName(filePath)}'),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error loading session data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading session data: $e')),
        );
      }
    }
  }
}
