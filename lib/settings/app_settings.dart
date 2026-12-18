import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User settings, saved on the device.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const _kOnboardingDone = 'onboardingDone';
  static const _kSpeechRate = 'speechRate';
  static const _kHaptics = 'haptics';
  static const _kRepeatWalk = 'repeatWalk';
  static const _kAimHints = 'aimHints';
  static const _kDemoMode = 'demoMode';
  static const _kZoom = 'zoom';
  static const _kShowBoxes = 'showBoxes';
  static const _kUseModel = 'useModel';

  /// Zoom levels offered in settings.
  static const List<double> zoomLevels = [1.0, 2.0, 3.0];

  bool get onboardingDone => _prefs.getBool(_kOnboardingDone) ?? false;
  set onboardingDone(bool value) => _set(_kOnboardingDone, value);

  /// Speech rate for the app's own voice, 0.3 (slow) to 0.8 (fast).
  double get speechRate => _prefs.getDouble(_kSpeechRate) ?? 0.5;
  set speechRate(double value) {
    _prefs.setDouble(_kSpeechRate, value);
    notifyListeners();
  }

  bool get haptics => _prefs.getBool(_kHaptics) ?? true;
  set haptics(bool value) => _set(_kHaptics, value);

  /// Repeat "walk sign" every few seconds while the walk sign stays on.
  bool get repeatWalk => _prefs.getBool(_kRepeatWalk) ?? true;
  set repeatWalk(bool value) => _set(_kRepeatWalk, value);

  /// Say when the signal is near the edge of the camera view.
  bool get aimHints => _prefs.getBool(_kAimHints) ?? true;
  set aimHints(bool value) => _set(_kAimHints, value);

  /// Use a simulated signal instead of the camera.
  bool get demoMode => _prefs.getBool(_kDemoMode) ?? false;
  set demoMode(bool value) => _set(_kDemoMode, value);

  /// Camera zoom. Zooming in makes a signal across the street bigger, but
  /// narrows the view, so the phone has to point closer to the signal.
  double get zoom => _prefs.getDouble(_kZoom) ?? 2.0;
  set zoom(double value) {
    _prefs.setDouble(_kZoom, value);
    notifyListeners();
  }

  /// Draw what the detector found over the camera view, for testing.
  bool get showBoxes => _prefs.getBool(_kShowBoxes) ?? false;
  set showBoxes(bool value) => _set(_kShowBoxes, value);

  /// Use the trained model. Off falls back to the simple colour detector.
  bool get useModel => _prefs.getBool(_kUseModel) ?? true;
  set useModel(bool value) => _set(_kUseModel, value);

  void _set(String key, bool value) {
    _prefs.setBool(key, value);
    notifyListeners();
  }
}
