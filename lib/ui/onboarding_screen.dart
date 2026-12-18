import 'package:flutter/material.dart';

/// A short introduction that explains what the app can and can't do.
/// Everything is plain text, so screen readers read it in order.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget heading(String s) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(s, style: text.titleLarge),
          ),
        );
    Widget para(String s) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(s, style: text.bodyLarge),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Welcome to Crosswalk Eyes')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  heading('What it does'),
                  para(
                    'Crosswalk Eyes uses the camera to read the pedestrian '
                    'signal across the street. It tells you by voice and '
                    'vibration whether the signal shows walk or don\'t walk.',
                  ),
                  heading('This is a prototype'),
                  para(
                    'The signal reader has not been tested at real '
                    'intersections yet. Do not rely on it to decide when to '
                    'cross. Keep using your cane or guide dog, your training, '
                    'and the sound of traffic.',
                  ),
                  para(
                    'It reads the signal only. It does not see cars, bikes or '
                    'turning vehicles.',
                  ),
                  heading('How to hold the phone'),
                  para(
                    'Hold the phone upright at chest height with the back '
                    'camera facing across the street. Move it slowly left and '
                    'right until the app finds the signal.',
                  ),
                  heading('What you will hear'),
                  para('Walk sign, three strong vibrations.'),
                  para('Don\'t walk, one long vibration.'),
                  para(
                    'Signal changing, don\'t start: the hand is flashing and '
                    'crossing time is ending. Two short vibrations.',
                  ),
                  para(
                    'Can\'t see the signal: the app lost it or is not sure. '
                    'A walk sign is never repeated from memory.',
                  ),
                  heading('Try it at home'),
                  para(
                    'Demo mode in Settings plays a simulated signal, so you '
                    'can learn the sounds and vibrations without going '
                    'outside.',
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(72),
                ),
                onPressed: onDone,
                child: const Text('I understand, start'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
