import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../detection/demo_signal.dart';
import '../detection/frame_pipeline.dart';
import '../detection/raw_frame.dart';
import '../feedback/feedback_service.dart';
import '../feedback/messages.dart';
import '../scan/scan_controller.dart';
import '../settings/app_settings.dart';
import 'settings_screen.dart';
import 'status_panel.dart';

/// The main screen: scanning starts as soon as it opens.
class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    required this.settings,
    required this.feedback,
    required this.onShowIntro,
  });

  final AppSettings settings;
  final FeedbackService feedback;
  final VoidCallback onShowIntro;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  late final ScanController _controller = ScanController(
    feedback: widget.feedback,
    settings: widget.settings,
  );

  static const Duration _frameInterval = Duration(milliseconds: 200);

  CameraController? _camera;
  int _rotation = 90;
  bool _busy = false;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  String? _cameraError;

  Timer? _demoTimer;
  DateTime? _demoStart;
  bool _demo = false;
  bool _wantRunning = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_onSettingsChanged);
    widget.feedback.setSpeechRate(widget.settings.speechRate);
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.feedback.screenReaderOn = MediaQuery.of(context)
        .accessibleNavigation;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.settings.removeListener(_onSettingsChanged);
    _stopSources();
    _controller.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_wantRunning && !_controller.running) _start();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_controller.running) {
        _stopSources();
        _controller.pause();
      }
    }
  }

  void _onSettingsChanged() {
    widget.feedback.setSpeechRate(widget.settings.speechRate);
    if (widget.settings.demoMode != _demo && _controller.running) {
      _stopSources();
      _start();
    }
  }

  Future<void> _start() async {
    _demo = widget.settings.demoMode;
    _cameraError = null;
    await WakelockPlus.enable();
    if (_demo) {
      _demoStart = DateTime.now();
      _demoTimer = Timer.periodic(_frameInterval, (_) {
        final elapsed = DateTime.now().difference(_demoStart!);
        _controller.onDetection(const DemoSignal().at(elapsed));
      });
      await _controller.start(demo: true);
    } else {
      final ok = await _startCamera();
      if (ok) {
        await _controller.start(demo: false);
      } else {
        await widget.feedback.say(Messages.noCamera);
      }
    }
    if (mounted) setState(() {});
  }

  Future<bool> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'No camera found');
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      _rotation = back.sensorOrientation;
      final camera = CameraController(
        back,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );
      _camera = camera;
      await camera.initialize();
      await camera.startImageStream(_onImage);
      return true;
    } on CameraException catch (e) {
      _cameraError = e.description ?? e.code;
      await _disposeCamera();
      return false;
    }
  }

  void _onImage(CameraImage image) {
    final now = DateTime.now();
    if (_busy || now.difference(_lastFrame) < _frameInterval) return;
    final isBgra = image.format.group == ImageFormatGroup.bgra8888;
    if (!isBgra && image.planes.length < 3) return;
    _busy = true;
    _lastFrame = now;
    final raw = RawFrame(
      format: isBgra ? RawFormat.bgra8888 : RawFormat.yuv420,
      width: image.width,
      height: image.height,
      planes: [for (final p in image.planes) Uint8List.fromList(p.bytes)],
      bytesPerRow: [for (final p in image.planes) p.bytesPerRow],
      bytesPerPixel: [for (final p in image.planes) p.bytesPerPixel ?? 1],
      rotationDegrees: _rotation,
    );
    detectInBackground(raw)
        .then((detection) {
          _controller.onDetection(detection);
        })
        .catchError((Object _) {
          // A bad frame is treated as "nothing seen".
        })
        .whenComplete(() => _busy = false);
  }

  void _stopSources() {
    _demoTimer?.cancel();
    _demoTimer = null;
    _disposeCamera();
  }

  Future<void> _disposeCamera() async {
    final camera = _camera;
    _camera = null;
    if (camera == null) return;
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
    } catch (_) {}
    await camera.dispose();
  }

  Future<void> _toggle() async {
    if (_controller.running) {
      _wantRunning = false;
      _stopSources();
      await WakelockPlus.disable();
      await _controller.pause();
    } else {
      _wantRunning = true;
      await _start();
    }
    if (mounted) setState(() {});
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          settings: widget.settings,
          onShowIntro: () {
            Navigator.of(context).pop();
            widget.onShowIntro();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crosswalk Eyes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Banner(demo: _demo),
              Expanded(child: ExcludeSemantics(child: _preview())),
              if (_cameraError != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    Messages.noCamera,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              StatusPanel(
                state: _controller.state,
                running: _controller.running,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(88),
                    textStyle: Theme.of(context).textTheme.headlineSmall,
                  ),
                  onPressed: _toggle,
                  child: Text(
                    _controller.running ? 'Pause scanning' : 'Start scanning',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final camera = _camera;
    if (_demo) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Icon(Icons.traffic, size: 120, color: Colors.white24),
        ),
      );
    }
    if (camera == null || !camera.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: camera.value.previewSize?.height ?? 480,
          height: camera.value.previewSize?.width ?? 640,
          child: CameraPreview(camera),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.demo});

  final bool demo;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        demo
            ? 'Demo mode: the signal is simulated.'
            : 'Prototype: always check traffic yourself.',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Colors.white),
      ),
    );
  }
}
