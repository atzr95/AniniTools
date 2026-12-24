import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:torch_light/torch_light.dart';

import 'keep_awake.dart';
import 'torch_guard.dart';

enum LightMode {
  normal('Normal', 'Light'),
  strobe('Strobe', 'Strobe'),
  sos('SOS', 'SOS'),
  red('Red', 'Red light', fillsScreen: true),
  screen('Screen', 'Screen light', fillsScreen: true);

  const LightMode(this.label, this.fullName, {this.fillsScreen = false});

  final String label, fullName;
  final bool fillsScreen;
}

typedef LightMessage = ({String text, bool error});

/// Stays on between screens. From a screen turn it on with switchLight(), which
/// also warns about the strobe and opens the lit screen.
class LightController extends ChangeNotifier {
  factory LightController() => _instance;
  LightController._();
  static final _instance = LightController._();

  bool _isOn = false;
  LightMode _mode = LightMode.normal;
  bool _torchAvailable = true;
  double _brightness = 1.0;
  double _strobeFrequency = 5.0;
  Color _screenColor = Colors.white;
  String _sosMessage = 'SOS';
  int? _autoOffMinutes;
  DateTime? _autoOffAt;
  Timer? _strobeTimer, _autoOffTimer;
  bool _brightnessChanged = false;

  /// Only while the light is on.
  AppLifecycleListener? _lifecycle;
  final _messages = StreamController<LightMessage>.broadcast();

  // Bumped when a mode starts or stops. A loop that wakes from an await with an
  // old value stops, so it can't touch the torch the next mode now owns.
  int _run = 0;

  bool get isOn => _isOn;
  LightMode get mode => _mode;
  bool get torchAvailable => _torchAvailable;

  double get brightness => _brightness;

  /// Flashes per second.
  double get strobeFrequency => _strobeFrequency;
  Color get screenColor => _screenColor;
  String get sosMessage => _sosMessage;

  /// Null for never.
  int? get autoOffMinutes => _autoOffMinutes;

  Duration? get timeLeft {
    final at = _autoOffAt;
    if (at == null) return null;
    final left = at.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  Stream<LightMessage> get messages => _messages.stream;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt('screen_light_color');
      if (saved != null) _screenColor = Color(saved);
    } catch (e) {
      debugPrint('Failed to load screen light color: $e');
    }
    // Returns false, does not throw, on devices without a torch.
    var available = false;
    try {
      available = await TorchLight.isTorchAvailable();
    } catch (e) {
      debugPrint('Torch check failed: $e');
    }
    _torchAvailable = available;
    if (!available && !_mode.fillsScreen) _mode = LightMode.screen;
    notifyListeners();
  }

  Future<void> turnOn() async {
    if (_isOn) return;
    if (!_mode.fillsScreen && !_torchAvailable) {
      _messages.add((text: 'No torch on this device', error: true));
      return;
    }
    _isOn = true;
    _lifecycle = AppLifecycleListener(onResume: _returned);
    _updateAwake();
    _startAutoOff();
    notifyListeners();
    await _start();
  }

  Future<void> turnOff() async {
    _isOn = false;
    _lifecycle?.dispose();
    _lifecycle = null;
    _updateAwake();
    _startAutoOff();
    notifyListeners();
    await _stop();
  }

  /// The other modes need a running app. An iPhone turns its torch off when it
  /// locks, Android does not.
  void _updateAwake() => keepAwake(
    this,
    _isOn &&
        (_mode != LightMode.normal ||
            defaultTargetPlatform == TargetPlatform.iOS),
  );

  /// The phone may have stopped the timers, and an iPhone the torch, while the
  /// app was in the background.
  Future<void> _returned() async {
    if (timeLeft == Duration.zero) return _autoOff();
    if (_mode != LightMode.normal) return;
    if (defaultTargetPlatform == TargetPlatform.iOS) return _start();
    // Android keeps the torch lit, so a dark one was turned off elsewhere.
    final run = _run;
    if (!await torchIsOn() && _isOn && run == _run) await turnOff();
  }

  /// A light that is on changes at once and keeps its auto-off time.
  Future<void> setMode(LightMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _updateAwake();
    notifyListeners();
    if (!_isOn) return;
    final stopped = _stop();
    final run = _run;
    await stopped;
    if (_isOn && run == _run) await _start();
  }

  void setStrobeFrequency(double hertz) {
    _strobeFrequency = hertz;
    notifyListeners();
    // Null while the strobe still starts: that start takes the new value.
    if (_strobeTimer != null) _startStrobe();
  }

  void setBrightness(double brightness) {
    _brightness = brightness;
    notifyListeners();
    if (_isOn && _mode.fillsScreen) _applyBrightness();
  }

  Future<void> setScreenColor(Color color) async {
    _screenColor = color;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('screen_light_color', color.toARGB32());
    } catch (e) {
      debugPrint('Failed to save screen light color: $e');
    }
  }

  void setSosMessage(String text) {
    final clean = text
        .toUpperCase()
        .replaceAll(RegExp('[^A-Z0-9 ]'), '')
        .trim();
    _sosMessage = clean.isEmpty ? 'SOS' : clean;
    notifyListeners();
  }

  /// Counts from now if the light is on, else from the moment it turns on.
  void setAutoOff(int? minutes) {
    _autoOffMinutes = minutes;
    _startAutoOff();
    notifyListeners();
  }

  void _startAutoOff() {
    _autoOffTimer?.cancel();
    _autoOffTimer = null;
    _autoOffAt = null;
    final minutes = _autoOffMinutes;
    if (minutes == null || !_isOn) {
      torchOffIn(null);
      return;
    }
    final time = Duration(minutes: minutes);
    _autoOffAt = DateTime.now().add(time);
    _autoOffTimer = Timer(time, _autoOff);
    torchOffIn(time);
  }

  void _autoOff() {
    if (!_isOn) return;
    turnOff();
    _messages.add((
      text: 'Light turned off after $_autoOffMinutes min',
      error: false,
    ));
  }

  Future<void> _start() async {
    final run = ++_run;
    bool live() => _isOn && run == _run;
    try {
      if (_mode.fillsScreen) {
        await _applyBrightness();
        return;
      }
      await TorchLight.enableTorch();
      if (!live()) return;
      if (_mode == LightMode.strobe) _startStrobe();
      if (_mode == LightMode.sos) unawaited(_runSos(run));
    } catch (e) {
      debugPrint('Failed to control flashlight: $e');
      if (live()) await _giveUp();
    }
  }

  Future<void> _giveUp() async {
    await turnOff();
    _messages.add((
      text: 'Could not control the light. Try again.',
      error: true,
    ));
  }

  Future<void> _stop() async {
    final run = ++_run;
    _strobeTimer?.cancel();
    _strobeTimer = null;
    if (_brightnessChanged) {
      _brightnessChanged = false;
      try {
        await ScreenBrightness().resetApplicationScreenBrightness();
      } catch (e) {
        _brightnessChanged = true;
        debugPrint('Failed to restore screen brightness: $e');
      }
    }
    // Turned on again during that wait: the torch belongs to the new run.
    if (run != _run || !_torchAvailable) return;
    try {
      await TorchLight.disableTorch();
    } catch (e) {
      debugPrint('Failed to disable torch: $e');
    }
  }

  Future<void> _applyBrightness() async {
    _brightnessChanged = true;
    try {
      await ScreenBrightness().setApplicationScreenBrightness(_brightness);
    } catch (e) {
      debugPrint('Failed to update screen brightness: $e');
    }
  }

  void _startStrobe() {
    final run = _run;
    bool live() => _isOn && run == _run;
    // Each tick is one whole flash: dark for the first half, lit for the rest.
    final half = Duration(milliseconds: (500 / _strobeFrequency).round());
    _strobeTimer?.cancel();
    _strobeTimer = Timer.periodic(half * 2, (_) async {
      if (!live()) return;
      try {
        await TorchLight.disableTorch();
        if (!live()) return;
        await Future.delayed(half);
        if (!live()) return;
        await TorchLight.enableTorch();
      } catch (e) {
        // One missed flash does not matter; the next tick tries again.
      }
    });
  }

  /// How often in a row the message may fail, a second apart.
  static const _sosTries = 10;

  Future<void> _runSos(int run) async {
    bool live() => _isOn && run == _run;
    var failures = 0;
    while (live()) {
      try {
        // Read again each round, so an edited message is sent next.
        final pattern = morsePattern(_sosMessage);
        for (var i = 0; i < pattern.length; i += 2) {
          if (!live()) return;
          await TorchLight.enableTorch();
          await Future.delayed(Duration(milliseconds: pattern[i]));
          if (!live()) return;
          await TorchLight.disableTorch();
          await Future.delayed(Duration(milliseconds: pattern[i + 1]));
        }
        failures = 0;
      } catch (e) {
        debugPrint('The SOS message was cut: $e');
        if (!live()) return;
        if (++failures == _sosTries) return _giveUp();
        await Future.delayed(const Duration(seconds: 1));
      }
    }
  }
}

/// Milliseconds: on, off, on, off...
List<int> morsePattern(String text) {
  const dot = 200, dash = 600, gapPart = 200, gapLetter = 600, gapWord = 1000;
  final pattern = <int>[];
  for (final word in text.toUpperCase().split(' ')) {
    if (pattern.isNotEmpty) pattern.last = gapWord;
    for (final letter in word.split('')) {
      final morse = _morse[letter];
      if (morse == null) continue;
      for (final symbol in morse.split('')) {
        pattern.addAll([symbol == '.' ? dot : dash, gapPart]);
      }
      pattern.last = gapLetter;
    }
  }
  return pattern;
}

const _morse = {
  'A': '.-',
  'B': '-...',
  'C': '-.-.',
  'D': '-..',
  'E': '.',
  'F': '..-.',
  'G': '--.',
  'H': '....',
  'I': '..',
  'J': '.---',
  'K': '-.-',
  'L': '.-..',
  'M': '--',
  'N': '-.',
  'O': '---',
  'P': '.--.',
  'Q': '--.-',
  'R': '.-.',
  'S': '...',
  'T': '-',
  'U': '..-',
  'V': '...-',
  'W': '.--',
  'X': '-..-',
  'Y': '-.--',
  'Z': '--..',
  '0': '-----',
  '1': '.----',
  '2': '..---',
  '3': '...--',
  '4': '....-',
  '5': '.....',
  '6': '-....',
  '7': '--...',
  '8': '---..',
  '9': '----.',
};
