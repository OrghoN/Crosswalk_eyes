import 'package:flutter/material.dart';

import 'feedback/feedback_service.dart';
import 'settings/app_settings.dart';
import 'ui/onboarding_screen.dart';
import 'ui/scan_screen.dart';

class CrosswalkEyesApp extends StatelessWidget {
  const CrosswalkEyesApp({
    super.key,
    required this.settings,
    required this.feedback,
  });

  final AppSettings settings;
  final FeedbackService feedback;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Crosswalk Eyes',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.amber,
          brightness: Brightness.dark,
        ),
      ),
      home: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => settings.onboardingDone
            ? ScanScreen(
                settings: settings,
                feedback: feedback,
                onShowIntro: () => settings.onboardingDone = false,
              )
            : OnboardingScreen(
                onDone: () => settings.onboardingDone = true,
              ),
      ),
    );
  }
}
