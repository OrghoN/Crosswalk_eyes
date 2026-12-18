import 'package:crosswalk_eyes/feedback/messages.dart';
import 'package:crosswalk_eyes/settings/app_settings.dart';
import 'package:crosswalk_eyes/signal/signal_state.dart';
import 'package:crosswalk_eyes/ui/onboarding_screen.dart';
import 'package:crosswalk_eyes/ui/settings_screen.dart';
import 'package:crosswalk_eyes/ui/status_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Runs Flutter's accessibility guideline checks on the current screen.
Future<void> expectAccessible(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

Widget wrap(Widget child) => MaterialApp(
  theme: ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.amber,
      brightness: Brightness.dark,
    ),
  ),
  home: child,
);

void main() {
  testWidgets('introduction screen meets accessibility guidelines', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var done = false;
    await tester.pumpWidget(wrap(OnboardingScreen(onDone: () => done = true)));
    await expectAccessible(tester);
    await tester.tap(find.text('I understand, start'));
    expect(done, isTrue);
    semantics.dispose();
  });

  testWidgets('settings screen meets accessibility guidelines', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await AppSettings.load();
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      wrap(SettingsScreen(settings: settings, onShowIntro: () {})),
    );
    await expectAccessible(tester);
    await tester.tap(find.text('3x'));
    await tester.pump();
    expect(settings.zoom, 3.0);
    await tester.scrollUntilVisible(find.text('Demo mode'), 200);
    await tester.tap(find.text('Demo mode'));
    await tester.pump();
    expect(settings.demoMode, isTrue);
    semantics.dispose();
  });

  for (final state in SignalState.values) {
    testWidgets('status panel for $state is readable and labelled', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(Scaffold(body: StatusPanel(state: state, running: true))),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      final node = tester.getSemantics(find.bySemanticsLabel('Signal status'));
      expect(node.value, Messages.label(state));
      semantics.dispose();
    });
  }
}
