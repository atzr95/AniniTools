import 'dart:io';

import 'package:aninitools/models/reporting_preferences.dart';
import 'package:aninitools/theme/app_theme.dart';
import 'package:aninitools/viewmodels/sensor_viewmodel.dart';
import 'package:aninitools/views/compass/compass_screen.dart';
import 'package:aninitools/views/sensors/sensor_check_screen.dart';
import 'package:aninitools/views/sensors/sensors_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const codec = StandardMethodCodec();
  const sensors = 'dev.fluttercommunity.plus/sensors';
  const names = [
    'accelerometer',
    'user_accel',
    'magnetometer',
    'gyroscope',
    'barometer',
  ];
  final asked = <String>[];
  var permission = 0;
  late SharedPreferences prefs;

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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    SensorViewModel.forgetSession();
    asked.clear();
    permission = 0;
    for (final name in [
      for (final name in [...names, 'method']) '$sensors/$name',
      'dev.fluttercommunity.plus/charging',
      'dev.fluttercommunity.plus/battery',
      'flutter.baseflow.com/geolocator_updates',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => switch (call.method) {
          'getBatteryLevel' => 82,
          'getBatteryState' => 'discharging',
          _ => null,
        },
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (call) async {
        if (call.method == 'requestPermission') asked.add('location');
        return switch (call.method) {
          'checkPermission' || 'requestPermission' => permission,
          'isLocationServiceEnabled' => true,
          _ => null,
        };
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (call) async {
        if (call.method != 'hasPermission') return null;
        if (call.arguments['request'] as bool) asked.add('microphone');
        return false;
      },
    );
  });

  void read(String channel, Object value) => binding.channelBuffers.push(
    channel,
    codec.encodeSuccessEnvelope(value),
    (_) {},
  );

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(theme: appTheme(), home: page));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Widget page({bool active = true}) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.item),
      child: SensorsPage(active: active),
    ),
  );

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Widget check() => ChangeNotifierProvider(
    create: (_) => SensorViewModel()..resume(),
    child: const SensorCheckScreen(),
  );

  testWidgets('it asks for a permission only on a tap on Enable', (
    tester,
  ) async {
    await open(tester, page());
    await open(tester, page(active: false));
    await open(tester, page());
    // Microphone level and Tuner, Altitude calculator and My location.
    expect(find.text('Tap to turn on'), findsNWidgets(4));
    await close(tester);
    await open(tester, check());
    expect(find.text('Enable'), findsNWidgets(2));
    expect(asked, isEmpty);
    await tap(tester, 'Sound pitch');
    expect(asked, ['microphone']);
    expect(find.text('Enable microphone'), findsOneWidget);
    await tap(tester, 'GPS');
    expect(asked, ['microphone', 'location']);
    // One row is open at a time.
    expect(find.text('Enable microphone'), findsNothing);
    await tap(tester, 'Enable location');
    expect(asked, ['microphone', 'location', 'location']);
    await close(tester);
  });

  void miss(Iterable<String> names) {
    for (final name in names) {
      binding.channelBuffers.push(
        '$sensors/$name',
        codec.encodeErrorEnvelope(code: 'NO_SENSOR'),
        (_) {},
      );
    }
  }

  testWidgets('a sensor the phone does not have has no tile', (tester) async {
    await open(tester, page());
    const optional = [
      'Magnetic field',
      'Vibration analyzer',
      'Acceleration meter',
    ];
    for (final name in optional) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    miss(names);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    for (final name in optional) {
      expect(find.text(name), findsNothing, reason: name);
    }
    for (final name in [
      'Microphone level',
      'Altitude calculator',
      'Tuner',
      'My location',
      'Sensor check',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('Sensor check does not count a missing sensor', (tester) async {
    await open(tester, check());
    read('$sensors/magnetometer', [40.0, 0.0, 0.0, 1.0]);
    read('$sensors/accelerometer', [0.0, 0.0, 9.8, 1.0]);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    // Battery, field, acceleration and orientation gave a reading.
    expect(find.text('4 of 9'), findsWidgets);
    expect(find.text('2 off, 1 to test, 2 waiting'), findsOneWidget);
    miss(['gyroscope', 'barometer']);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('4 of 7'), findsWidgets);
    expect(find.text('Not on this device'), findsNWidgets(2));
    await close(tester);
    // The page counts the same at once, before new readings.
    await open(tester, page());
    miss(['gyroscope', 'barometer']);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('4 of 7 work, 2 off'), findsOneWidget);
    await close(tester);
  });

  testWidgets('on an iPhone the page leaves pressure and proximity alone', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    SensorViewModel.forgetSession();
    await open(tester, page());
    // No total, as Sensor check counts these two as well.
    expect(find.textContaining(RegExp(r'^\d work')), findsOneWidget);
    await close(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  test('the word for the field follows the field of the Earth', () {
    expect(fieldWord(12), 'Weaker than usual');
    expect(fieldWord(48), 'Normal');
    expect(fieldWord(90), 'Stronger than usual');
  });

  testWidgets('the info button opens About', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ReportingPreferences(prefs, apply: (_) async {}),
        child: MaterialApp(theme: appTheme(), home: page()),
      ),
    );
    await tester.tap(find.byTooltip('About AniniTools'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Privacy & data'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  // Flat on the table, turned so that [x] and [y] give the heading.
  Future<void> turn(WidgetTester tester, double x, double y) async {
    read('$sensors/magnetometer', [x, y, -30.0, 1.0]);
    read('$sensors/accelerometer', [0.0, 0.0, 9.8, 1.0]);
    await tester.pump();
  }

  double? heading(WidgetTester tester) =>
      tester.widget<CompassDial>(find.byType(CompassDial)).heading;

  testWidgets('the compass goes from 350 to 10 degrees through north', (
    tester,
  ) async {
    await open(tester, const CompassScreen());
    expect(heading(tester), isNull);
    await turn(tester, 5.2, 29.5);
    await tester.pump(const Duration(milliseconds: 40));
    // The first reading shows at once, without a sweep from north.
    expect(heading(tester), closeTo(350, 1));
    for (var i = 0; i < 20; i++) {
      await turn(tester, -5.2, 29.5);
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 34));
        expect(heading(tester), anyOf(greaterThan(349), lessThan(11)));
      }
    }
    expect(heading(tester), closeTo(10, 1));
    expect(find.text('North'), findsOneWidget);
    await close(tester);
  });

  testWidgets('too little turning does not calibrate the compass', (
    tester,
  ) async {
    await open(tester, const CompassScreen());
    await turn(tester, 0, 30);
    await tester.pump(const Duration(milliseconds: 40));
    await tap(tester, 'Calibrate');
    await turn(tester, 1, 30);
    await tap(tester, 'Finish');
    expect(find.text('Not enough turning. Try again.'), findsOneWidget);
    expect(find.text('Calibrate'), findsOneWidget);
    await close(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('tiles, rows and the compass fit 360, text $scale', (
      tester,
    ) async {
      permission = 2;
      const size = Size(360, 640);
      void readAll() {
        for (final name in names) {
          read('$sensors/$name', [-1.0, 20.0, 9.8, 1.0]);
        }
        read('flutter.baseflow.com/geolocator_updates', {
          'latitude': -33.8568,
          'longitude': 151.2153,
          'altitude': -1250.4,
          'accuracy': 5.0,
          'speed': 40.0,
        });
      }

      await open(tester, page(), size: size, scale: scale);
      readAll();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('151.2153° E'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);

      await open(tester, check(), size: size, scale: scale);
      for (final label in [
        'Total magnetic field',
        'Sound pitch',
        'GPS',
        'Acceleration',
        'Orientation',
        'Gyroscope',
        'Pressure',
      ]) {
        readAll();
        await tester.pump(const Duration(milliseconds: 200));
        await tap(tester, label);
        expect(tester.takeException(), isNull, reason: label);
      }
      await close(tester);

      await open(tester, const CompassScreen(), size: size, scale: scale);
      expect(tester.takeException(), isNull);
      readAll();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('33.8568° S'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
