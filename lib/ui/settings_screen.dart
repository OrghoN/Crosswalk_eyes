import 'package:flutter/material.dart';

import '../settings/app_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onShowIntro,
  });

  final AppSettings settings;
  final VoidCallback onShowIntro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              title: const Text('Vibration'),
              subtitle: const Text('Vibrate when the signal changes'),
              value: settings.haptics,
              onChanged: (v) => settings.haptics = v,
            ),
            SwitchListTile(
              title: const Text('Repeat walk sign'),
              subtitle: const Text('Say "walk sign" every few seconds'),
              value: settings.repeatWalk,
              onChanged: (v) => settings.repeatWalk = v,
            ),
            SwitchListTile(
              title: const Text('Aiming hints'),
              subtitle: const Text(
                'Say when the signal is to your left or '
                'right',
              ),
              value: settings.aimHints,
              onChanged: (v) => settings.aimHints = v,
            ),
            ListTile(
              title: const Text('Camera zoom'),
              subtitle: const Text(
                'More zoom helps with signals across a wide street, but you '
                'need to point closer to the signal',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<double>(
                segments: [
                  for (final z in AppSettings.zoomLevels)
                    ButtonSegment<double>(
                      value: z,
                      label: Text('${z.toStringAsFixed(0)}x'),
                      tooltip: '${z.toStringAsFixed(0)} times zoom',
                    ),
                ],
                selected: {settings.zoom},
                onSelectionChanged: (s) => settings.zoom = s.first,
              ),
            ),
            SwitchListTile(
              title: const Text('Use the trained model'),
              subtitle: const Text(
                'Off uses a simple colour detector, which is less reliable',
              ),
              value: settings.useModel,
              onChanged: (v) => settings.useModel = v,
            ),
            SwitchListTile(
              title: const Text('Show detection boxes'),
              subtitle: const Text(
                'For testing: draws what the app found over the camera view',
              ),
              value: settings.showBoxes,
              onChanged: (v) => settings.showBoxes = v,
            ),
            SwitchListTile(
              title: const Text('Demo mode'),
              subtitle: const Text(
                'Use a simulated signal instead of the '
                'camera',
              ),
              value: settings.demoMode,
              onChanged: (v) => settings.demoMode = v,
            ),
            ListTile(
              title: const Text('Speech rate'),
              subtitle: Text(
                'Used when VoiceOver or TalkBack is off. '
                '${_rateLabel(settings.speechRate)}',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Slider(
                value: settings.speechRate,
                min: 0.3,
                max: 0.8,
                divisions: 5,
                label: _rateLabel(settings.speechRate),
                semanticFormatterCallback: (v) => _rateLabel(v),
                onChanged: (v) => settings.speechRate = v,
              ),
            ),
            ListTile(
              title: const Text('Show the introduction again'),
              trailing: const Icon(Icons.chevron_right),
              onTap: onShowIntro,
            ),
          ],
        ),
      ),
    );
  }

  static String _rateLabel(double rate) {
    if (rate < 0.45) return 'Slow';
    if (rate < 0.6) return 'Normal';
    return 'Fast';
  }
}
