// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Street Detection';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get stream => 'Stream';

  @override
  String get logs => 'Logs';

  @override
  String get startStreaming => 'Start Streaming';

  @override
  String get stopStreaming => 'Stop Streaming';

  @override
  String get cameraNotAvailable => 'Camera not available';

  @override
  String get cameraNotAvailableSimulator =>
      'Camera not available in simulator. Use a physical device for camera testing.';

  @override
  String get connected => 'Connected';

  @override
  String get disconnected => 'Disconnected';

  @override
  String get connecting => 'Connecting...';

  @override
  String get streamingStatus => 'Streaming Status';

  @override
  String get framesSent => 'Frames Sent';

  @override
  String get connectionStatus => 'Connection Status';

  @override
  String get backToDashboard => 'Back to Dashboard';

  @override
  String get noLogs => 'No logs available';

  @override
  String get clearLogs => 'Clear Logs';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get arabic => 'Arabic';

  @override
  String get active => 'Active';

  @override
  String get inactive => 'Inactive';

  @override
  String get streamDescription => 'Start live video streaming to backend GPU';

  @override
  String get logsDescription => 'View application logs and events';

  @override
  String get appStarted => 'Application started successfully';

  @override
  String get readyToStream => 'Ready to start video streaming';

  @override
  String get cameraConfigured => 'Camera permissions configured';

  @override
  String get backendReady => 'Backend connection ready';

  @override
  String get noCameras => 'No cameras available';

  @override
  String get initializingCamera => 'Initializing camera...';

  @override
  String get cameraInitFailed => 'Failed to initialize camera';

  @override
  String get cameraNotInitialized => 'Camera not initialized';

  @override
  String get streamingInProgress => 'Streaming already in progress';

  @override
  String get startingStream => 'Starting video stream...';

  @override
  String get streamingStarted => 'Streaming started';

  @override
  String get streamingFailed => 'Failed to start streaming';

  @override
  String get streamingStopped => 'Streaming stopped';

  @override
  String frameSent(int count) {
    return 'Frame sent successfully (Total: $count)';
  }

  @override
  String get sendFrameFailed => 'Failed to send frame';

  @override
  String backendStatus(int status) {
    return 'Backend returned status: $status';
  }

  @override
  String get clearLogsConfirm => 'Are you sure you want to clear all logs?';

  @override
  String get cancel => 'Cancel';

  @override
  String get clear => 'Clear';

  @override
  String get backendNotReady =>
      'Backend server may not be ready. Starting anyway...';

  @override
  String get connectionLost => 'Connection lost. Check backend server.';

  @override
  String get cameraCaptureFailed => 'Failed to capture frame';

  @override
  String get settings => 'Settings';

  @override
  String get settingsDescription =>
      'Configure backend server and app preferences';

  @override
  String get backendSettings => 'Backend Server';

  @override
  String get backendUrl => 'Backend URL';

  @override
  String get backendUrlDescription =>
      'Enter the IP address or hostname of your backend server';

  @override
  String get backendUrlHint => 'Example: http://192.168.1.100:8000';

  @override
  String get save => 'Save';

  @override
  String get reset => 'Reset';

  @override
  String get invalidUrl =>
      'Please enter a valid URL (must start with http:// or https://)';

  @override
  String get settingsSaved => 'Settings saved successfully';

  @override
  String get saveFailed => 'Failed to save settings';

  @override
  String get resetToDefault => 'Reset to default';

  @override
  String get backendUrlUpdated => 'Backend URL updated';

  @override
  String get important => 'Important';

  @override
  String get backendUrlInfo =>
      'Make sure your iPhone and backend computer are on the same Wi-Fi network. If your computer\'s IP address changes, update it here.';

  @override
  String get offsetSettings => 'Offset Settings';

  @override
  String get offsetSettingsDescription =>
      'Configure object GPS offset calculations';

  @override
  String get leftObjectOffset => 'Left Object Offset (m)';

  @override
  String get leftObjectOffsetHint => 'Offset distance for objects on left side';

  @override
  String get rightObjectOffset => 'Right Object Offset (m)';

  @override
  String get rightObjectOffsetHint =>
      'Offset distance for objects on right side';

  @override
  String get bearingSource => 'Bearing Source:';

  @override
  String get gpsHeading => 'GPS Heading';

  @override
  String get compass => 'Compass';

  @override
  String get manual => 'Manual';

  @override
  String get manualBearing => 'Manual Bearing (0-360°):';

  @override
  String get saveOffsetSettings => 'Save Offset Settings';

  @override
  String get sessions => 'Sessions';

  @override
  String get sessionsDescription =>
      'View all detection sessions and their data';

  @override
  String get clearAllSessions => 'Clear All Sessions';

  @override
  String get clearAllSessionsConfirm =>
      'Are you sure you want to delete all session history?';

  @override
  String get delete => 'Delete';

  @override
  String get clearAllSessionsTooltip => 'Clear all sessions';

  @override
  String get noSessionsYet => 'No sessions yet';

  @override
  String get noSessionsDescription =>
      'Start a session in the Stream page to see it here';

  @override
  String get session => 'Session';

  @override
  String get sessionId => 'Session ID';

  @override
  String get startTime => 'Start Time';

  @override
  String get endTime => 'End Time';

  @override
  String get duration => 'Duration';

  @override
  String get framesAnalyzed => 'Frames Analyzed';

  @override
  String get detectionsReceived => 'Detections Received';

  @override
  String get detectionsSaved => 'Detections Saved';

  @override
  String get duplicatesFiltered => 'Duplicates Filtered';

  @override
  String get file => 'File';

  @override
  String get viewDetectionData => 'View Detection Data';

  @override
  String get close => 'Close';

  @override
  String get errorReadingSessionFile => 'Error reading session file';

  @override
  String get sessionFileNotFound => 'Session file not found at:';

  @override
  String get errorLoadingSessionData => 'Error loading session data';

  @override
  String get sessionStarted => 'Session started and streaming:';

  @override
  String get sessionSavedSuccessfully => 'Session saved successfully';

  @override
  String get ok => 'OK';

  @override
  String get startSession => 'Start Session';

  @override
  String get stopSave => 'Stop + Save';

  @override
  String get detections => 'Detections';

  @override
  String totalDetections(int count) {
    return 'Total: $count detections';
  }

  @override
  String get noDetectionsInSession => 'No detections in this session';

  @override
  String get gps => 'GPS:';

  @override
  String get timestamp => 'Timestamp';
}
