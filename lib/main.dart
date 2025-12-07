import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'services/language_service.dart';
import 'services/log_service.dart';
import 'services/stream_service.dart';
import 'pages/dashboard_page.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => LogService()),
        ChangeNotifierProvider(create: (_) => StreamService()),
      ],
      child: const StreetDetectionApp(),
    ),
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


