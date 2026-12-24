import 'dart:io';

import 'package:aninitools/models/text_style_config.dart';
import 'package:aninitools/theme/app_theme.dart';
import 'package:aninitools/viewmodels/sensor_viewmodel.dart';
import 'package:aninitools/views/tools/accelerometer_screen.dart';
import 'package:aninitools/views/tools/altitude_calculator_screen.dart';
import 'package:aninitools/views/tools/decibel_meter_screen.dart';
import 'package:aninitools/views/tools/location_screen.dart';
import 'package:aninitools/views/tools/metal_detector_screen.dart';
import 'package:aninitools/views/tools/tool_parts.dart';
import 'package:aninitools/views/tools/tuner_screen.dart';
import 'package:aninitools/views/tools/vibration_analyzer_screen.dart';
import 'package:aninitools/widgets/kit/kit.dart';
import 'package:aninitools/widgets/text_styles/neon_glow_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'background.dart';

/// [send] is one new measurement of everything.
class FakeSensors extends SensorViewModel {
  final available = {
    'magnetic',
    'sound',
    'pressure',
    'linearAcceleration',
    'gps',
  };
  int version = 1;
  double field = 47.2, level = -29.4, hPa = 1004.8, speed = 11.8;
  double? height = 66;
  double shake = 1.84, along = 0;
  bool location = true, loading = false, fresh = true, microphone = true;
  bool asking = false;
  String gps = 'GPS Ready';

  void send() {
    version++;
    notifyListeners();
  }

  @override
  bool isSensorAvailable(String name) => available.contains(name);
  final lacking = <String>{};
  @override
  bool isSensorMissing(String name) => lacking.contains(name);
  @override
  int sampleVersion(String name) => version;
  @override
  double get magneticField => field;
  @override
  double get decibel => level;
  @override
  double get gpsAccuracy => 6;
  @override
  double? get gpsHeading => isMoving ? 273 : null;
  @override
  double get pitchFrequency => 440;
  @override
  String get pitchNote => 'A4';
  @override
  double get pressure => hPa;
  @override
  double? get altitude => height;
  @override
  double get latitude => 3.139;
  @override
  double get longitude => 101.6869;
  @override
  double get gpsSpeed => speed;
  @override
  double get gpsSpeedKmh => speed * 3.6;
  @override
  bool get gpsSpeedFresh => fresh;
  @override
  bool get hasLocationPermission => location;
  @override
  bool get isLoadingGPS => loading;
  @override
  String get gpsStatus => gps;
  @override
  bool get isRequestingSound => asking;
  @override
  bool get soundPermissionDenied => !microphone;
  @override
  double get linearAccelMagnitude => shake;
  @override
  double get linearAccelPeakMagnitude => shake;
  @override
  double get linearAccelY => along;
  @override
  double get linearAccelYMax => along;
  @override
  double get linearAccelYMin => along;
}

void mockAudio() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final name in [
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
  }
  messenger.setMockMethodCallHandler(
    const MethodChannel('xyz.luan/audioplayers'),
    (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['playerId'];
        messenger.setMockMethodCallHandler(
          MethodChannel('xyz.luan/audioplayers/events/$id'),
          (_) async => null,
        );
      }
      return null;
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockAudio);

  // The letters of the test font are too wide to check what fits.
  setUpAll(() async {
    final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
    final bytes = await File(
      '${artifacts.path}/material_fonts/Roboto-Regular.ttf',
    ).readAsBytes();
    await (FontLoader(
      'Roboto',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  Future<void> open(
    WidgetTester tester,
    Widget screen,
    FakeSensors model, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ChangeNotifierProvider<SensorViewModel>(
        create: (_) => model,
        child: MaterialApp(theme: appTheme(), home: screen),
      ),
    );
    await tester.pump();
  }

  Future<void> send(WidgetTester tester, FakeSensors model, int times) async {
    for (var i = 0; i < times; i++) {
      model.send();
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  final screens = <String, Widget>{
    'magnetic field': const MetalDetectorScreen(),
    'microphone': const DecibelMeterScreen(),
    'altitude': const AltitudeCalculatorScreen(),
    'vibration': const VibrationAnalyzerScreen(),
    'acceleration': const AccelerometerScreen(),
    'location': const LocationScreen(),
    'tuner': const TunerScreen(),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name fits a small phone and text at 200 %', (tester) async {
      for (final scale in [1.0, 2.0]) {
        final model = FakeSensors();
        const size = Size(360, 640);
        await open(tester, screen, model, size: size, scale: scale);
        await send(tester, model, 12);
        for (final tab in ['History', 'Frequency', 'Speed']) {
          final segment = find.descendant(
            of: find.byWidgetPredicate((widget) => widget is SegmentedBar),
            matching: find.text(tab),
          );
          if (segment.evaluate().isEmpty) continue;
          await tester.ensureVisible(segment);
          await tester.tap(segment);
          await tester.pump(const Duration(seconds: 1));
        }
        model
          ..available.removeAll({'sound', 'gps'})
          ..microphone = false
          ..fresh = false
          ..gps = 'Location reading is old. Try again.';
        await send(tester, model, 1);
        model.location = false;
        await send(tester, model, 1);
        expect(tester.takeException(), isNull);
        await close(tester);
      }
    });
  }

  testWidgets(
    'magnetic field calibrates from ten readings, then shows change',
    (tester) async {
      final model = FakeSensors();
      await open(tester, const MetalDetectorScreen(), model);
      expect(find.text('Hold the phone still'), findsOneWidget);
      await send(tester, model, 9);
      // Total and Baseline.
      expect(find.text('47.2 µT'), findsNWidgets(2));
      expect(find.textContaining('No signal'), findsOneWidget);

      // 1.2 µT over the 3 µT limit is 24 % of the 5 µT range.
      model.field = 47.2 + 4.2;
      await send(tester, model, 60);
      expect(find.text('4.2'), findsOneWidget);
      expect(find.text('Weak 24 %'), findsOneWidget);
      // Twice the range is half the strength.
      tester.widget<SliderRow>(find.byType(SliderRow)).onChanged!(110);
      await tester.pump();
      expect(find.text('Weak 12 %'), findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(find.text('Tap Calibrate to start'), findsOneWidget);
      await tester.tap(find.text('Calibrate'));
      await send(tester, model, 10);
      expect(find.text('51.4 µT'), findsNWidgets(2));
      await close(tester);
    },
  );

  testWidgets('the metal beeps follow the signal and stop with it', (
    tester,
  ) async {
    var beeps = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') beeps++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final model = FakeSensors();
    await open(tester, const MetalDetectorScreen(), model);
    await send(tester, model, 10);
    expect(beeps, 0);

    // A strength of 1.5 %, then none: the smallest step there is.
    model.field = 47.2 + 3.075;
    await send(tester, model, 60);
    expect(beeps, greaterThan(0));
    model.field = 47.2;
    await send(tester, model, 10);
    beeps = 0;
    await send(tester, model, 20);
    expect(beeps, 0);

    // A signal that grows with every reading must not put the beep off.
    for (var i = 0; i < 30; i++) {
      model.field += .25;
      await send(tester, model, 1);
    }
    expect(beeps, greaterThan(1));

    // No reading comes in the background to end the beeps.
    await leaveApp();
    beeps = 0;
    await tester.pump(const Duration(seconds: 3));
    expect(beeps, 0);
    await returnToApp();
    await send(tester, model, 10);
    expect(beeps, greaterThan(0));
    await close(tester);
  });

  testWidgets('a neon flicker that is switched off stays off', (tester) async {
    Future<void> show(NeonFlickerMode mode) => tester.pumpWidget(
      MaterialApp(
        home: NeonGlowText(
          text: 'HI',
          primaryColor: Colors.white,
          glowColor: Colors.red,
          flickerMode: mode,
        ),
      ),
    );
    Future<bool> flickers() async {
      var moved = false;
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        moved |= tester.hasRunningAnimations;
      }
      return moved;
    }

    await show(NeonFlickerMode.subtle);
    await tester.pumpAndSettle();
    await show(NeonFlickerMode.heavy);
    expect(await flickers(), isTrue);
    await show(NeonFlickerMode.none);
    expect(await flickers(), isFalse);
  });

  testWidgets('sea level pressure moves in steps of 1 hPa when set by hand', (
    tester,
  ) async {
    final model = FakeSensors()
      ..location = false
      ..available.remove('gps');
    await open(tester, const AltitudeCalculatorScreen(), model);
    // The barometer works without location.
    expect(find.text('Location is off'), findsOneWidget);
    await tester.tap(find.text('Pressure and heights'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1013.25 hPa'), findsOneWidget);
    expect(find.text('70.6 m'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);

    await tester.tap(find.text('Set sea level pressure'));
    await tester.pump(const Duration(seconds: 1));
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect((slider.max - slider.min) / slider.divisions!, 1);
    slider.onChanged!(1020);
    await tester.pump();
    expect(find.text('1020.00 hPa'), findsOneWidget);
    expect(find.text('126.5 m'), findsOneWidget);

    await tester.tap(find.text('Set sea level pressure'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('70.6 m'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a phone without a barometer still shows the GPS height', (
    tester,
  ) async {
    final model = FakeSensors()
      ..available.remove('pressure')
      ..lacking.add('pressure');
    await open(tester, const AltitudeCalculatorScreen(), model);
    await send(tester, model, 2);
    expect(find.text('66.0'), findsOneWidget);
    expect(find.text('No barometer'), findsOneWidget);
    expect(find.text('Match GPS'), findsNothing);
    await tester.tap(find.text('Pressure and heights'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Forecast'), findsNothing);
    expect(find.text('Mount Kinabalu'), findsOneWidget);
    await close(tester);
  });

  test('a climb starts the forecast again, GPS noise does not', () {
    final samples = <PressureSample>[];
    void add(int minute, double pressure, double? height) =>
        addPressure(samples, (
          time: DateTime(2026, 1, 1, 0, minute),
          pressure: pressure,
          height: height,
        ));
    add(0, 1004, null);
    add(1, 1004, 60);
    add(1, 1003, 60);
    add(2, 1003, 72);
    expect(samples, hasLength(3));
    add(3, 1001, 80);
    expect(samples.single.pressure, 1001);
  });

  testWidgets('only Speed needs location; an old speed is not shown', (
    tester,
  ) async {
    final model = FakeSensors()..location = false;
    await open(tester, const AccelerometerScreen(), model);
    expect(find.text('Steady'), findsOneWidget);
    await tester.tap(find.text('Speed'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Location is off'), findsOneWidget);
    model.location = true;
    await send(tester, model, 1);
    expect(find.text('42.5'), findsOneWidget);
    model
      ..fresh = false
      ..gps = 'Location reading is old. Try again.';
    await send(tester, model, 1);
    expect(find.text('42.5'), findsNothing);
    expect(find.text('Location reading is old'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the place is copied only on a tap, in the form of map apps', (
    tester,
  ) async {
    final copied = <String>[];
    var fail = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method != 'Clipboard.setData') return null;
      if (fail) throw PlatformException(code: 'clipboard');
      copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final model = FakeSensors();
    await open(tester, const LocationScreen(), model);
    await send(tester, model, 2);
    expect(find.text('3.13900°'), findsOneWidget);
    expect(find.textContaining('Accurate within 6\u00a0m'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('West'), findsOneWidget);
    expect(copied, isEmpty);
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copied, ['3.139000, 101.686900']);
    expect(find.text('Copied'), findsOneWidget);

    fail = true;
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(find.text('Copied'), findsNothing);
    expect(find.text('Could not copy. Try again.'), findsOneWidget);

    // GPS gives any heading to a phone that lies still.
    model.speed = .3;
    await send(tester, model, 1);
    expect(find.text('West'), findsNothing);
    expect(find.text('No'), findsOneWidget);
    final copy = tester.getRect(find.byType(ConfirmButton));
    model.gps = 'Location reading is old. Try again.';
    await send(tester, model, 1);
    expect(find.text('Location reading is old'), findsOneWidget);
    expect(tester.getRect(find.byType(ConfirmButton)), copy);
    await close(tester);
  });

  testWidgets('an old GPS height does not set the barometer', (tester) async {
    final model = FakeSensors();
    await open(tester, const AltitudeCalculatorScreen(), model);
    await send(tester, model, 2);
    VoidCallback? match() =>
        tester.widget<ConfirmButton>(find.byType(ConfirmButton)).onPressed;
    expect(match(), isNotNull);
    model.gps = 'Location reading is old. Try again.';
    await send(tester, model, 1);
    expect(find.textContaining('Old reading'), findsOneWidget);
    expect(find.text('Waiting for GPS'), findsOneWidget);
    expect(match(), isNull);
    await close(tester);
  });

  testWidgets('a height that is lost between two updates breaks nothing', (
    tester,
  ) async {
    final model = FakeSensors();
    await open(tester, const AltitudeCalculatorScreen(), model);
    await send(tester, model, 2);
    model.height = null;
    await tester.tap(find.text('Reset'));
    await tester.pump();
    await tester.tap(find.text('Match GPS'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('66.0'), findsOneWidget);
    expect(find.text('Matched'), findsOneWidget);
    await send(tester, model, 1);
    expect(find.text('No height yet'), findsOneWidget);
    await close(tester);
  });

  test('a chart scale holds all values in four even steps', () {
    for (final (low, high) in [
      (0.0, 0.0), (0.0, 3.07), (-2.4, 6.1), (65.4, 71.7), (-3.2, 8848.0), //
    ]) {
      final scale = chartScale(low, high, least: .1, unit: 'm');
      expect(scale.min, lessThanOrEqualTo(low));
      expect(scale.max, greaterThanOrEqualTo(high));
      expect(scale.grid, hasLength(5));
    }
    expect(chartScale(0, 3.07, least: .1, unit: 'm').max, 4);
  });
}
