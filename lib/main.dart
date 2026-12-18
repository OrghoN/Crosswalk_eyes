import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'feedback/feedback_service.dart';
import 'settings/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The app is held upright, pointed across the street.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final settings = await AppSettings.load();
  final feedback = DeviceFeedbackService();
  await feedback.init();
  runApp(CrosswalkEyesApp(settings: settings, feedback: feedback));
}
