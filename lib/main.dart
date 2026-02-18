import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'services/language_service.dart';
import 'services/log_service.dart';
import 'services/stream_service.dart';
import 'services/settings_service.dart';
import 'services/location_service.dart';
import 'services/sensor_service.dart';
import 'services/session_manager.dart';
import 'services/detection_storage_service.dart';
import 'services/sessions_service.dart';
import 'pages/dashboard_page.dart';

void main() {
  // Set custom error widget builder
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      child: Container(
        color: Colors.white,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'An error occurred',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (kDebugMode)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    details.exception.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  };
  
  // Add error handling for Flutter framework errors
  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
    // Log to console in production
    debugPrint('Flutter Error: ${details.exception}');
  };
  
  // Handle platform errors (async errors)
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Platform Error: $error');
    if (kDebugMode) {
      FlutterError.presentError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
        ),
      );
    }
    return true;
  };
  
  // Run the app with error boundary
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized(); // Ensure Flutter binding is initialized
      
      // Allow all orientations - app responds to device rotation
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      
      runApp(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageService()),
            ChangeNotifierProvider(create: (_) => LogService()),
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider(create: (_) => LocationService()),
            ChangeNotifierProvider(create: (_) => SensorService()),
            ChangeNotifierProvider(create: (_) => SessionManager()),
            ChangeNotifierProvider(create: (_) => DetectionStorageService()),
            ChangeNotifierProvider(create: (_) => SessionsService()),
            ChangeNotifierProxyProvider<SettingsService, StreamService>(
              create: (_) => StreamService(),
              update: (context, settingsService, streamService) {
                streamService ??= StreamService();
                streamService.setSettingsService(settingsService);
                // Get location, sensor, session manager, and detection storage services from context
                final locationService = Provider.of<LocationService>(context, listen: false);
                final sensorService = Provider.of<SensorService>(context, listen: false);
                final sessionManager = Provider.of<SessionManager>(context, listen: false);
                final detectionStorage = Provider.of<DetectionStorageService>(context, listen: false);
                streamService.setLocationService(locationService);
                streamService.setSensorService(sensorService);
                streamService.setSessionManager(sessionManager);
                streamService.setDetectionStorage(detectionStorage);
                return streamService;
              },
            ),
          ],
          child: const StreetDetectionApp(),
        ),
      );
    },
    (error, stack) {
      debugPrint('Uncaught error: $error');
      debugPrint('Stack trace: $stack');
    },
  );
}

class StreetDetectionApp extends StatelessWidget {
  const StreetDetectionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageService>(
      builder: (context, languageService, _) {
        return MaterialApp(
          title: 'Street Detection',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en'),
            Locale('ar'),
          ],
          locale: languageService.currentLocale,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
            useMaterial3: true,
            fontFamily: languageService.currentLocale.languageCode == 'ar'
                ? 'Arial'
                : null,
          ),
          home: const DashboardPage(),
        );
      },
    );
  }
}


