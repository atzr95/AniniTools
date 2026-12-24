import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

enum BeatDetectorStartResult { success, permissionDenied, error }

class BeatDetector {
  BeatDetector({this.onSustainChange, this.onStopped});

  /// 0 (only very loud sound counts) to 1 (very sensitive).
  double sensitivity = 0.5;

  void Function(bool sustainOn)? onSustainChange;

  /// Only when capture stops by itself, not after [stop].
  VoidCallback? onStopped;

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  StreamSubscription<RecordState>? _stateSubscription;
  bool _running = false;
  bool _paused = false;
  bool _sustainOn = false;

  int _consecutiveLowEnergyChunks = 0;

  Future<BeatDetectorStartResult> start() async {
    if (_running) return BeatDetectorStartResult.success;

    try {
      if (!await _recorder.hasPermission()) {
        return BeatDetectorStartResult.permissionDenied;
      }

      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
          audioInterruption: AudioInterruptionMode.pauseResume,
        ),
      );
      _running = true;
      _paused = false;
      _stateSubscription = _recorder.onStateChanged().listen(
        (state) {
          _paused = state == RecordState.pause;
          if (state == RecordState.stop) {
            _stopBySystem();
          } else if (state == RecordState.pause && _sustainOn) {
            _sustainOn = false;
            onSustainChange?.call(false);
          }
        },
        onError: (Object error) {
          debugPrint('BeatDetector recorder error: $error');
          _stopBySystem();
        },
      );
      _subscription = stream.listen(
        _handleAudioChunk,
        onError: (Object e) {
          debugPrint('BeatDetector audio stream error: $e');
          _stopBySystem();
        },
      );
      return BeatDetectorStartResult.success;
    } catch (e) {
      debugPrint('BeatDetector failed to start: $e');
      return BeatDetectorStartResult.error;
    }
  }

  void _handleAudioChunk(Uint8List data) {
    if (!_running || _paused) return;

    final energy = _calculateEnergy(data);
    final minThreshold = 0.05 * (1.0 - sensitivity * 0.7);
    final isLoudEnough = energy > minThreshold;

    _consecutiveLowEnergyChunks = isLoudEnough
        ? 0
        : _consecutiveLowEnergyChunks + 1;

    if (isLoudEnough && !_sustainOn) {
      _sustainOn = true;
      onSustainChange?.call(true);
    } else if (_consecutiveLowEnergyChunks >= 3 && _sustainOn) {
      _sustainOn = false;
      onSustainChange?.call(false);
    }
  }

  /// Reads every second PCM16 sample. The thresholds are tuned to this.
  double _calculateEnergy(Uint8List data) {
    if (data.isEmpty) return 0.0;
    double energy = 0.0;
    for (int i = 0; i < data.length - 1; i += 4) {
      final sample = (data[i + 1] << 8) | data[i];
      final amplitude = sample > 32767 ? sample - 65536 : sample;
      final normalized = amplitude / 32768.0;
      energy += normalized * normalized;
    }
    return energy / (data.length / 4);
  }

  Future<void> _stopBySystem() async {
    if (!_running) return;
    await stop();
    onStopped?.call();
  }

  Future<void> stop() async {
    _running = false;
    await _stateSubscription?.cancel();
    _stateSubscription = null;
    await _subscription?.cancel();
    _subscription = null;

    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (e) {
      debugPrint('BeatDetector.stop recorder error: $e');
    }

    _consecutiveLowEnergyChunks = 0;

    if (_sustainOn) {
      _sustainOn = false;
      onSustainChange?.call(false);
    }
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _recorder.dispose();
    } catch (e) {
      debugPrint('BeatDetector recorder dispose error: $e');
    }
  }
}
