import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// The application title
  ///
  /// In en, this message translates to:
  /// **'Street Detection'**
  String get appTitle;

  /// Dashboard page title
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// Stream page title
  ///
  /// In en, this message translates to:
  /// **'Stream'**
  String get stream;

  /// Logs page title
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// Button to start video streaming
  ///
  /// In en, this message translates to:
  /// **'Start Streaming'**
  String get startStreaming;

  /// Button to stop video streaming
  ///
  /// In en, this message translates to:
  /// **'Stop Streaming'**
  String get stopStreaming;

  /// Error message when camera is not available
  ///
  /// In en, this message translates to:
  /// **'Camera not available'**
  String get cameraNotAvailable;

  /// Message when camera not available in simulator
  ///
  /// In en, this message translates to:
  /// **'Camera not available in simulator. Use a physical device for camera testing.'**
  String get cameraNotAvailableSimulator;

  /// Connection status
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// Disconnection status
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get disconnected;

  /// Connection in progress
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get connecting;

  /// Streaming status label
  ///
  /// In en, this message translates to:
  /// **'Streaming Status'**
  String get streamingStatus;

  /// Frames sent label
  ///
  /// In en, this message translates to:
  /// **'Frames Sent'**
  String get framesSent;

  /// Connection status label
  ///
  /// In en, this message translates to:
  /// **'Connection Status'**
  String get connectionStatus;

  /// Back button text
  ///
  /// In en, this message translates to:
  /// **'Back to Dashboard'**
  String get backToDashboard;

  /// Message when no logs are available
  ///
  /// In en, this message translates to:
  /// **'No logs available'**
  String get noLogs;

  /// Button to clear logs
  ///
  /// In en, this message translates to:
  /// **'Clear Logs'**
  String get clearLogs;

  /// Language label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// English language name
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// Arabic language name
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabic;

  /// Active status
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// Inactive status
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactive;

  /// Description for stream card
  ///
  /// In en, this message translates to:
  /// **'Start live video streaming to backend GPU'**
  String get streamDescription;

  /// Description for logs card
  ///
  /// In en, this message translates to:
  /// **'View application logs and events'**
  String get logsDescription;

  /// Log message when app starts
  ///
  /// In en, this message translates to:
  /// **'Application started successfully'**
  String get appStarted;

  /// Log message when ready
  ///
  /// In en, this message translates to:
  /// **'Ready to start video streaming'**
  String get readyToStream;

  /// Log message about camera
  ///
  /// In en, this message translates to:
  /// **'Camera permissions configured'**
  String get cameraConfigured;

  /// Log message about backend
  ///
  /// In en, this message translates to:
  /// **'Backend connection ready'**
  String get backendReady;

  /// Error when no cameras found
  ///
  /// In en, this message translates to:
  /// **'No cameras available'**
  String get noCameras;

  /// Log message when initializing camera
  ///
  /// In en, this message translates to:
  /// **'Initializing camera...'**
  String get initializingCamera;

  /// Error initializing camera
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize camera'**
  String get cameraInitFailed;

  /// Error when camera not initialized
  ///
  /// In en, this message translates to:
  /// **'Camera not initialized'**
  String get cameraNotInitialized;

  /// Warning when streaming already active
  ///
  /// In en, this message translates to:
  /// **'Streaming already in progress'**
  String get streamingInProgress;

  /// Log when starting stream
  ///
  /// In en, this message translates to:
  /// **'Starting video stream...'**
  String get startingStream;

  /// Log when stream started
  ///
  /// In en, this message translates to:
  /// **'Streaming started'**
  String get streamingStarted;

  /// Error when streaming fails
  ///
  /// In en, this message translates to:
  /// **'Failed to start streaming'**
  String get streamingFailed;

  /// Log when streaming stopped
  ///
  /// In en, this message translates to:
  /// **'Streaming stopped'**
  String get streamingStopped;

  /// Log when frame is sent
  ///
  /// In en, this message translates to:
  /// **'Frame sent successfully (Total: {count})'**
  String frameSent(int count);

  /// Error when frame send fails
  ///
  /// In en, this message translates to:
  /// **'Failed to send frame'**
  String get sendFrameFailed;

  /// Warning about backend status
  ///
  /// In en, this message translates to:
  /// **'Backend returned status: {status}'**
  String backendStatus(int status);

  /// Confirmation dialog text
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to clear all logs?'**
  String get clearLogsConfirm;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Clear button
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// Warning when backend health check fails
  ///
  /// In en, this message translates to:
  /// **'Backend server may not be ready. Starting anyway...'**
  String get backendNotReady;

  /// Warning when connection is lost
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Check backend server.'**
  String get connectionLost;

  /// Error when camera frame capture fails
  ///
  /// In en, this message translates to:
  /// **'Failed to capture frame'**
  String get cameraCaptureFailed;

  /// Settings page title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Description for settings card
  ///
  /// In en, this message translates to:
  /// **'Configure backend server and app preferences'**
  String get settingsDescription;

  /// Backend settings section title
  ///
  /// In en, this message translates to:
  /// **'Backend Server'**
  String get backendSettings;

  /// Backend URL input label
  ///
  /// In en, this message translates to:
  /// **'Backend URL'**
  String get backendUrl;

  /// Description for backend URL field
  ///
  /// In en, this message translates to:
  /// **'Enter the IP address or hostname of your backend server'**
  String get backendUrlDescription;

  /// Hint text for backend URL field
  ///
  /// In en, this message translates to:
  /// **'Example: http://192.168.1.100:8000'**
  String get backendUrlHint;

  /// Save button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Reset button
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// Error message for invalid URL
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL (must start with http:// or https://)'**
  String get invalidUrl;

  /// Success message when settings are saved
  ///
  /// In en, this message translates to:
  /// **'Settings saved successfully'**
  String get settingsSaved;

  /// Error message when save fails
  ///
  /// In en, this message translates to:
  /// **'Failed to save settings'**
  String get saveFailed;

  /// Reset to default message
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get resetToDefault;

  /// Log message when backend URL is updated
  ///
  /// In en, this message translates to:
  /// **'Backend URL updated'**
  String get backendUrlUpdated;

  /// Important info label
  ///
  /// In en, this message translates to:
  /// **'Important'**
  String get important;

  /// Information about backend URL configuration
  ///
  /// In en, this message translates to:
  /// **'Make sure your iPhone and backend computer are on the same Wi-Fi network. If your computer\'s IP address changes, update it here.'**
  String get backendUrlInfo;

  /// Offset settings section title
  ///
  /// In en, this message translates to:
  /// **'Offset Settings'**
  String get offsetSettings;

  /// Description for offset settings section
  ///
  /// In en, this message translates to:
  /// **'Configure object GPS offset calculations'**
  String get offsetSettingsDescription;

  /// Left object offset input label
  ///
  /// In en, this message translates to:
  /// **'Left Object Offset (m)'**
  String get leftObjectOffset;

  /// Hint text for left object offset
  ///
  /// In en, this message translates to:
  /// **'Offset distance for objects on left side'**
  String get leftObjectOffsetHint;

  /// Right object offset input label
  ///
  /// In en, this message translates to:
  /// **'Right Object Offset (m)'**
  String get rightObjectOffset;

  /// Hint text for right object offset
  ///
  /// In en, this message translates to:
  /// **'Offset distance for objects on right side'**
  String get rightObjectOffsetHint;

  /// Bearing source label
  ///
  /// In en, this message translates to:
  /// **'Bearing Source:'**
  String get bearingSource;

  /// GPS heading option
  ///
  /// In en, this message translates to:
  /// **'GPS Heading'**
  String get gpsHeading;

  /// Compass option
  ///
  /// In en, this message translates to:
  /// **'Compass'**
  String get compass;

  /// Manual option
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual;

  /// Manual bearing label
  ///
  /// In en, this message translates to:
  /// **'Manual Bearing (0-360°):'**
  String get manualBearing;

  /// Save offset settings button
  ///
  /// In en, this message translates to:
  /// **'Save Offset Settings'**
  String get saveOffsetSettings;

  /// Sessions page title
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessions;

  /// Description for sessions card
  ///
  /// In en, this message translates to:
  /// **'View all detection sessions and their data'**
  String get sessionsDescription;

  /// Clear all sessions dialog title
  ///
  /// In en, this message translates to:
  /// **'Clear All Sessions'**
  String get clearAllSessions;

  /// Clear all sessions confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete all session history?'**
  String get clearAllSessionsConfirm;

  /// Delete button
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Tooltip for clear all sessions button
  ///
  /// In en, this message translates to:
  /// **'Clear all sessions'**
  String get clearAllSessionsTooltip;

  /// Message when no sessions exist
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get noSessionsYet;

  /// Description when no sessions exist
  ///
  /// In en, this message translates to:
  /// **'Start a session in the Stream page to see it here'**
  String get noSessionsDescription;

  /// Session label
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get session;

  /// Session ID label
  ///
  /// In en, this message translates to:
  /// **'Session ID'**
  String get sessionId;

  /// Start time label
  ///
  /// In en, this message translates to:
  /// **'Start Time'**
  String get startTime;

  /// End time label
  ///
  /// In en, this message translates to:
  /// **'End Time'**
  String get endTime;

  /// Duration label
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// Frames analyzed label
  ///
  /// In en, this message translates to:
  /// **'Frames Analyzed'**
  String get framesAnalyzed;

  /// Detections received label
  ///
  /// In en, this message translates to:
  /// **'Detections Received'**
  String get detectionsReceived;

  /// Detections saved label
  ///
  /// In en, this message translates to:
  /// **'Detections Saved'**
  String get detectionsSaved;

  /// Duplicates filtered label
  ///
  /// In en, this message translates to:
  /// **'Duplicates Filtered'**
  String get duplicatesFiltered;

  /// File label
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get file;

  /// View detection data button
  ///
  /// In en, this message translates to:
  /// **'View Detection Data'**
  String get viewDetectionData;

  /// Close button
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Error message when reading session file fails
  ///
  /// In en, this message translates to:
  /// **'Error reading session file'**
  String get errorReadingSessionFile;

  /// Error message when session file not found
  ///
  /// In en, this message translates to:
  /// **'Session file not found at:'**
  String get sessionFileNotFound;

  /// Error message when loading session data fails
  ///
  /// In en, this message translates to:
  /// **'Error loading session data'**
  String get errorLoadingSessionData;

  /// Message when session starts
  ///
  /// In en, this message translates to:
  /// **'Session started and streaming:'**
  String get sessionStarted;

  /// Success message when session is saved
  ///
  /// In en, this message translates to:
  /// **'Session saved successfully'**
  String get sessionSavedSuccessfully;

  /// OK button
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Start session button
  ///
  /// In en, this message translates to:
  /// **'Start Session'**
  String get startSession;

  /// Stop and save button
  ///
  /// In en, this message translates to:
  /// **'Stop + Save'**
  String get stopSave;

  /// Detections label
  ///
  /// In en, this message translates to:
  /// **'Detections'**
  String get detections;

  /// Total detections count
  ///
  /// In en, this message translates to:
  /// **'Total: {count} detections'**
  String totalDetections(int count);

  /// Message when no detections in session
  ///
  /// In en, this message translates to:
  /// **'No detections in this session'**
  String get noDetectionsInSession;

  /// GPS label
  ///
  /// In en, this message translates to:
  /// **'GPS:'**
  String get gps;

  /// Timestamp label
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get timestamp;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
