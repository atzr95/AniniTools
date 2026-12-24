import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:torch_light/torch_light.dart';

import '../../../services/beat_detector.dart';
import '../../../services/keep_awake.dart';
import '../../../services/light_controller.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/kit/kit.dart';
import 'concert_settings.dart';
import 'options_sheet.dart';
import 'sign.dart';

class ConcertShow extends StatefulWidget {
  const ConcertShow(this.settings, {super.key});

  final ConcertSettings settings;

  static Route<void> route(BuildContext context, ConcertSettings settings) {
    final less = AppMotion.less(context);
    return PageRouteBuilder<void>(
      transitionDuration: less ? AppMotion.fade : AppMotion.time,
      reverseTransitionDuration: less ? AppMotion.fade : AppMotion.small,
      pageBuilder: (_, _, _) => ConcertShow(settings),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  State<ConcertShow> createState() => _ConcertShowState();
}

class _ConcertShowState extends State<ConcertShow> {
  late final _settings = widget.settings;
  final _detector = BeatDetector();

  /// Off after a problem, while the saved choice stays on.
  late bool _beatOn = _settings.beatSync;

  bool _controls = true, _over = false, _torchOn = false, _bright = false;
  late final Timer _hide;
  Timer? _flash;
  DateTime _lastFlash = DateTime(0);
  String? _beatProblem;

  /// Set while the app is in the background: ends when the beat has stopped.
  Future<void>? _away;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    keepAwake(this, true);
    _lifecycle = AppLifecycleListener(
      onHide: () => _away = _stopBeat(),
      onResume: _comeBack,
    );
    _detector
      ..onSustainChange = _follow
      ..onStopped = () => _beatOff('The microphone stopped.');
    _settings.addListener(_changed);
    _hide = Timer(const Duration(seconds: 4), () {
      // A screen reader cannot find controls that are gone.
      if (MediaQuery.accessibleNavigationOf(context)) return;
      setState(() => _controls = false);
    });
    _start();
  }

  void _changed() {
    _detector.sensitivity = _settings.beatSensitivity;
    setState(() {});
  }

  Future<void> _start() async {
    const portrait = [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ];
    const landscape = [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ];
    await SystemChrome.setPreferredOrientations(switch (_settings.orientation) {
      ScreenOrientation.portrait => portrait,
      ScreenOrientation.landscape => landscape,
      ScreenOrientation.auto => [...portrait, ...landscape],
    });
    if (_over) return;
    try {
      _bright = true;
      await ScreenBrightness().setApplicationScreenBrightness(1);
    } catch (e) {
      debugPrint('Failed to set max brightness: $e');
    }
    if (_over) return;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (_beatOn) await _startBeat();
  }

  /// Runs as soon as the show closes, so the phone turns back at once.
  void _end() {
    if (_over) return;
    _over = true;
    _lifecycle.dispose();
    _hide.cancel();
    _settings.removeListener(_changed);
    _stopBeat();
    _detector.dispose();
    keepAwake(this, false);
    if (_bright) {
      ScreenBrightness().resetApplicationScreenBrightness().catchError(
        (Object e) => debugPrint('Failed to restore brightness: $e'),
      );
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Portrait first, to turn back from landscape, then the lock of main.dart.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    Future.delayed(const Duration(milliseconds: 300), () {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    });
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  Future<void> _startBeat() async {
    if (!LightController().torchAvailable) {
      return _beatOff('No torch on this device');
    }
    if (!await confirmStrobe(context)) return _beatOff(null);
    // The beat needs the torch for itself.
    if (LightController().isOn) await LightController().turnOff();
    if (_over || _away != null || !_beatOn) return;
    _detector.sensitivity = _settings.beatSensitivity;
    final result = await _detector.start();
    // Left or turned off while the phone asked for the microphone.
    if (_over || _away != null || !_beatOn) return _detector.stop();
    switch (result) {
      case BeatDetectorStartResult.success:
        break;
      case BeatDetectorStartResult.permissionDenied:
        _beatOff('Microphone access needed. Allow access in app settings.');
      case BeatDetectorStartResult.error:
        _beatOff('Could not start the microphone.');
    }
  }

  Future<void> _stopBeat() async {
    _follow(false);
    await _detector.stop();
  }

  Future<void> _comeBack() async {
    final away = _away;
    if (away == null) return;
    await away;
    // Left again, or closed, during that wait.
    if (_over || _away != away) return;
    _away = null;
    if (_beatOn) await _startBeat();
  }

  /// The beat did not start or it stopped by itself.
  void _beatOff(String? problem) {
    if (_over) return;
    _follow(false);
    _hide.cancel();
    setState(() {
      _beatProblem = problem;
      _controls = true;
      _beatOn = false;
    });
  }

  void _setBeat(bool on) {
    _beatProblem = null;
    _beatOn = on;
    _settings.change(() => _settings.beatSync = on);
    on ? _startBeat() : _stopBeat();
  }

  /// A new flash waits until the highest flash rate allows it.
  void _follow(bool loud) {
    _flash?.cancel();
    if (!loud) return _setTorch(false);
    final wait =
        Duration(milliseconds: (1000 / _settings.strobeFrequency).round()) -
        DateTime.now().difference(_lastFlash);
    _flash = Timer(wait.isNegative ? Duration.zero : wait, () {
      _lastFlash = DateTime.now();
      _setTorch(true);
    });
  }

  void _setTorch(bool on) {
    if (on == _torchOn) return;
    _torchOn = on;
    (on ? TorchLight.enableTorch() : TorchLight.disableTorch()).catchError(
      (Object e) => debugPrint('Failed to switch the torch on the beat: $e'),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (popped, _) {
      if (popped) _end();
    },
    child: Theme(
      data: appTheme(_settings.accent),
      child: Scaffold(
        backgroundColor: AppColors.stage,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              onTapHint: _controls ? 'Hide controls' : 'Show controls',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _hide.cancel();
                  setState(() => _controls = !_controls);
                },
                // Along the long side, unless the phone turned the screen.
                child: RotatedBox(
                  quarterTurns:
                      _settings.orientation == ScreenOrientation.auto &&
                          MediaQuery.orientationOf(context) ==
                              Orientation.portrait
                      ? 1
                      : 0,
                  child: Sign(_settings, scrolls: true),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedSwitcher(
                duration: AppMotion.small,
                child: _controls ? _panel(AppLayout.of(context)) : null,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _beat() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SwitchRow(
        label: 'Follow the beat',
        value: _beatOn,
        onChanged: _setBeat,
        note: _beatProblem,
        bad: true,
      ),
      if (_beatOn) BeatSensitivityRow(_settings),
    ],
  );

  Widget _stop() => AppButton(
    'Stop',
    kind: AppButtonKind.plain,
    onPressed: () => Navigator.pop(context),
  );

  Widget _panel(AppLayout layout) => Listener(
    onPointerDown: (_) => _hide.cancel(),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: AppSize.sheetMax,
        maxHeight: layout.screen.height * .85,
      ),
      child: Material(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpace.group,
            AppSpace.item,
            AppSpace.group,
            layout.bottom + AppSpace.tight,
          ),
          // A phone held sideways has no height to give: side by side there.
          child: layout.screen.height < 500 && !hasLargeText(context)
              ? Row(
                  children: [
                    Expanded(child: _beat()),
                    const SizedBox(width: AppSpace.group),
                    SizedBox(width: 160, child: _stop()),
                  ],
                )
              : Column(
                  children: [
                    _beat(),
                    const SizedBox(height: AppSpace.group),
                    _stop(),
                  ],
                ),
        ),
      ),
    ),
  );
}
