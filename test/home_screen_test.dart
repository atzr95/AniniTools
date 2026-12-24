import 'package:aninitools/models/prefs.dart';
import 'package:aninitools/services/light_controller.dart';
import 'package:aninitools/theme/app_theme.dart';
import 'package:aninitools/views/flashlight/light_page.dart';
import 'package:aninitools/views/flashlight/lit_screen.dart';
import 'package:aninitools/views/home_screen.dart';
import 'package:aninitools/views/sensors/sensors_page.dart';
import 'package:aninitools/widgets/kit/light_icon.dart';
import 'package:aninitools/widgets/kit/pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const sensors = 'dev.fluttercommunity.plus/sensors';
  final running = <String>{};

  setUp(() async {
    running.clear();
    SharedPreferences.setMockInitialValues({});
    await Prefs().init();
    for (final name in [
      'accelerometer',
      'user_accel',
      'magnetometer',
      'gyroscope',
      'barometer',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel('$sensors/$name'), (
        call,
      ) async {
        call.method == 'listen' ? running.add(name) : running.remove(name);
        return null;
      });
    }
    for (final name in [
      '$sensors/method',
      'dev.fluttercommunity.plus/charging',
      'dev.fluttercommunity.plus/battery',
      'proximity_sensor',
      'proximity_sensor_enable',
      'com.llfbandit.record/messages',
      'github.com/aaassseee/screen_brightness',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => switch (call.method) {
          'getBatteryLevel' => 82,
          'getBatteryState' => 'discharging',
          'getScreenBrightness' => .5,
          _ => null,
        },
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.svprdga.torchlight/main'),
      (_) async => true,
    );
    // Location is not allowed, and a request for it fails the test.
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (call) async => call.method == 'checkPermission'
          ? 0
          : fail('asked for ${call.method}'),
    );
    await LightController().setMode(LightMode.normal);
  });

  Future<void> open(WidgetTester tester, Size size, double scale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
      top: 47,
      bottom: 34,
    );
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        navigatorObservers: [pageRoutes],
        onGenerateRoute: (settings) => MaterialPageRoute(
          settings: settings,
          builder: (_) => Scaffold(body: Text('${settings.name}')),
        ),
        home: const HomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  bool active(WidgetTester tester, Type page) =>
      switch (tester.widget(find.byType(page, skipOffstage: false))) {
        LightPage(:final active) => active,
        SensorsPage(:final active) => active,
        _ => throw StateError('$page'),
      };

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('the switch changes page and sensors at 390, text $scale', (
      tester,
    ) async {
      await open(tester, const Size(390, 844), scale);
      expect(running, {'accelerometer', 'magnetometer'});

      // The page behind has the same word as its title.
      await tester.tap(find.text('Sensors').hitTestable());
      await settle(tester);
      expect(active(tester, LightPage), isFalse);
      expect(running, containsAll(['gyroscope', 'user_accel']));

      await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
      await settle(tester);
      expect(running, {'accelerometer', 'magnetometer'});

      for (final mode in LightMode.values) {
        await LightController().setMode(mode);
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('both pages show and run at 820, text $scale', (tester) async {
      await open(tester, const Size(820, 1180), scale);
      expect(find.byType(PageView), findsNothing);
      expect(active(tester, LightPage), isTrue);
      expect(active(tester, SensorsPage), isTrue);
      expect(running, containsAll(['magnetometer', 'gyroscope']));
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  for (final size in const [Size(744, 1133), Size(1180, 820)]) {
    testWidgets('both pages share one grid at ${size.width}', (tester) async {
      await open(tester, size, 1);
      Rect part(Finder child) => tester.getRect(
        find.ancestor(of: child, matching: find.byType(Pressable)).first,
      );
      Rect tile(String name) => part(find.text(name));
      final light = part(find.byType(LightIcon).first);
      final level = tile('Spirit level'), last = tile('Concert mode');
      expect(light.width, light.height);
      expect(level.height, lessThanOrEqualTo(level.width));
      expect(level.top, tile('Acceleration meter').top);
      expect(level.bottom, tile('Acceleration meter').bottom);
      expect(last.top, tile('Sensor check').top);
      expect(last.bottom, tile('Sensor check').bottom);
      expect(last.bottom, lessThan(size.height));
      await close(tester);
    });
  }

  testWidgets('a slow tap on the picture of any tile opens its tool', (
    tester,
  ) async {
    await open(tester, const Size(820, 1180), 1);
    for (final tool in Tool.values) {
      final tile = tester.getRect(
        find
            .ancestor(
              of: find.text(tool.label),
              matching: find.byType(Pressable),
            )
            .first,
      );
      final finger = await tester.startGesture(
        tile.bottomRight - const Offset(20, 20),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await finger.up();
      await settle(tester);
      await settle(tester);
      expect(find.text(tool.route), findsOneWidget);
      expect(tester.getSize(find.byType(Scaffold).last), const Size(820, 1180));
      Navigator.pop(tester.element(find.text(tool.route)));
      await settle(tester);
      await settle(tester);
    }
    await close(tester);
  });

  testWidgets('a full screen on top stops the sensors, a sheet does not', (
    tester,
  ) async {
    await open(tester, const Size(390, 844), 1);
    await tester.tap(find.text('Auto-off'));
    await settle(tester);
    expect(running, isNotEmpty);
    await tester.tap(find.text('5 min'));
    await settle(tester);
    expect(LightController().autoOffMinutes, 5);

    await LightController().setMode(LightMode.screen);
    await tester.pump();
    await tester.tap(find.text('Off'));
    await settle(tester);
    expect(find.byType(LitScreen), findsOneWidget);
    expect(running, isEmpty);

    await tester.tap(find.text('Turn off'));
    await settle(tester);
    expect(find.byType(LitScreen), findsNothing);
    expect(LightController().isOn, isFalse);
    expect(running, {'accelerometer', 'magnetometer'});
    LightController().setAutoOff(null);
    await close(tester);
  });

  testWidgets('the app opens on Light, also after it closed on Sensors', (
    tester,
  ) async {
    await open(tester, const Size(390, 844), 1);
    await tester.tap(find.text('Sensors').hitTestable());
    await settle(tester);
    expect(active(tester, SensorsPage), isTrue);
    await close(tester);
    await open(tester, const Size(390, 844), 1);
    expect(active(tester, LightPage), isTrue);
    await close(tester);
  });
}
