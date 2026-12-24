import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../pitch_detector.dart';

/// Levels are dBFS (digital, 0 is the loudest), not calibrated sound pressure.
class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  final AudioRecorder _recorder = AudioRecorder();
  Timer? _recordingTimer;
  StreamSubscription<Uint8List>? _audioSubscription;
  StreamSubscription<RecordState>? _stateSubscription;
  bool _paused = false;
  Future<void>? _starting;
  int _amplitudeFailures = 0;
  static const _maxAmplitudeFailures = 5; // 0.5 s of failed 100 ms polls

  // Both controllers share the microphone, so they share one listener count.
  int _listeners = 0;
  late final _decibelController = StreamController<double>.broadcast(
    onListen: _retain,
    onCancel: _release,
  );
  late final _pitchController = StreamController<PitchData>.broadcast(
    onListen: _retain,
    onCancel: _release,
  );

  void _retain() {
    if (_listeners++ == 0) startMonitoring();
  }

  void _release() {
    if (--_listeners == 0) _stop();
  }

  Stream<double> get decibelStream => _decibelController.stream;
  Stream<PitchData> get pitchStream => _pitchController.stream;

  /// Also the retry: it keeps the listeners of other screens.
  Future<void> startMonitoring() {
    if (_recordingTimer != null) {
      // A new listener during an interruption gets no samples; tell it why.
      if (_paused) _reportPaused();
      return Future<void>.value();
    }
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  final List<double> _audioBuffer = [];
  int _newSamples = 0;
  static const int _sampleRate = 44100;
  static const int _pitchStep = 2048; // A new pitch about every 46 ms

  /// Shows no prompt.
  Future<bool> isAllowed() async {
    try {
      return await _recorder.hasPermission(request: false);
    } catch (e) {
      debugPrint('Microphone permission check failed: $e');
      return false;
    }
  }

  /// The recorder's hasPermission() shows the system prompt if not yet asked.
  Future<bool> requestPermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (e) {
      debugPrint('Microphone permission request failed: $e');
      return false;
    }
  }

  Future<void> _start() async {
    try {
      // A quick re-subscribe can race the _stop() that _release() did not await.
      await _stop();

      if (!await requestPermission()) {
        throw StateError('Microphone permission denied');
      }

      // The last listener may have left during the awaits; opening the mic now
      // would leave it open until the app closes.
      if (_listeners == 0) return;

      final stream = await _recorder.startStream(
        // The Sensors page opens the microphone by itself, so music from another
        // app must go on: on Android any other mode stops it. Without
        // allowBluetooth a headset keeps its music quality.
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
          audioInterruption: defaultTargetPlatform == TargetPlatform.android
              ? AudioInterruptionMode.none
              : AudioInterruptionMode.pauseResume,
          iosConfig: const IosRecordConfig(
            categoryOptions: [
              IosAudioCategoryOption.mixWithOthers,
              IosAudioCategoryOption.defaultToSpeaker,
              IosAudioCategoryOption.allowBluetoothA2DP,
            ],
          ),
        ),
      );

      // Same race, now with the mic open.
      if (_listeners == 0) {
        await _stop();
        // A new screen came during that stop and waits for this start.
        if (_listeners > 0) await _start();
        return;
      }

      // Tells the screen that the microphone is ready before the first tone.
      _pitchController.add(PitchData(frequency: 0.0, noteName: '--'));

      _audioSubscription = stream.listen(
        (data) {
          if (!_paused) _processAudioData(data);
        },
        onError: (error) {
          debugPrint('Audio recording error: $error');
          _reportError(error);
        },
      );

      _paused = false;
      _amplitudeFailures = 0;
      _stateSubscription = _recorder.onStateChanged().listen((state) {
        _paused = state == RecordState.pause;
        if (_paused) {
          _audioBuffer.clear();
          _reportPaused();
        } else if (state == RecordState.stop) {
          _reportError(StateError('Microphone stopped'));
        }
      }, onError: _reportError);

      _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (
        _,
      ) async {
        // A timer callback has no caller to catch for it, so catch here.
        try {
          final amplitude = await _recorder.getAmplitude();
          _amplitudeFailures = 0;
          if (_paused) return;

          _decibelController.add(amplitude.current.clamp(-160, 0).toDouble());
        } catch (e) {
          debugPrint('Amplitude read failed: $e');
          // One failed poll can be a hiccup; stop only if it keeps failing.
          if (++_amplitudeFailures >= _maxAmplitudeFailures) _reportError(e);
        }
      });
    } catch (e) {
      debugPrint('Error starting sound monitoring: $e');
      _reportError(e);
    }
  }

  void _reportPaused() {
    final error = StateError('Microphone interrupted; waiting to resume');
    _decibelController.addError(error);
    _pitchController.addError(error);
  }

  void _reportError(Object error) {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _decibelController.addError(error);
    _pitchController.addError(error);
    _stop();
  }

  void _processAudioData(Uint8List data) {
    final samples = <double>[];
    for (int i = 0; i < data.length - 1; i += 2) {
      // Little-endian 16-bit PCM to -1..1.
      final sample = (data[i] | (data[i + 1] << 8)).toSigned(16) / 32768.0;
      samples.add(sample);
    }

    _audioBuffer.addAll(samples);
    _newSamples += samples.length;
    if (_audioBuffer.length < pitchSamples || _newSamples < _pitchStep) return;
    _newSamples = 0;
    _audioBuffer.removeRange(0, _audioBuffer.length - pitchSamples);

    final frequency = detectPitch(_audioBuffer, _sampleRate);
    _pitchController.add(
      PitchData(
        frequency: frequency ?? 0.0,
        noteName: frequency == null ? '--' : frequencyToNote(frequency),
      ),
    );
  }

  static String frequencyToNote(double frequency) {
    const noteNames = [
      'C',
      'C#',
      'D',
      'D#',
      'E',
      'F',
      'F#',
      'G',
      'G#',
      'A',
      'A#',
      'B',
    ];

    // From A4 (440 Hz); +9 because A is at index 9.
    final halfSteps = 12 * (math.log(frequency / 440) / math.log(2));
    final noteIndex = (halfSteps.round() + 9) % 12;
    final octave = ((halfSteps.round() + 9) / 12).floor() + 4;

    return '${noteNames[noteIndex]}$octave';
  }

  Future<void> _stop() async {
    _paused = true;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _audioBuffer.clear();
    await _stateSubscription?.cancel();
    _stateSubscription = null;
    await _audioSubscription?.cancel();
    _audioSubscription = null;

    // stop() releases the microphone. Do not dispose the recorder: the next
    // _start() uses it again.
    try {
      if (await _recorder.isRecording()) await _recorder.stop();
    } catch (e) {
      debugPrint('Error stopping sound monitoring: $e');
    }
  }
}

class PitchData {
  final double frequency; // Hz, 0 for no tone
  final String noteName; // "A4", "C#5", or "--" for no tone

  PitchData({required this.frequency, required this.noteName});
}
