import 'package:aninitools/models/prefs.dart';
import 'package:aninitools/services/light_controller.dart';
import 'package:aninitools/theme/app_theme.dart';
import 'package:aninitools/views/flashlight/sos_dialog.dart';
import 'package:aninitools/widgets/kit/light_icon.dart';
import 'package:aninitools/widgets/kit/light_switch.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'background.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final light = LightController();
  final torchCalls = <String>[];

  /// Null gives the brightness back to the phone.
  final brightness = <double?>[];
  var torchFails = false, awake = false, torchLit = true;
  int? offIn;

  void mock(
    String channel,
    Future<Object?> Function(MethodCall call) handler,
  ) => binding.defaultBinaryMessenger.setMockMethodCallHandler(
    MethodChannel(channel),
    handler,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefs().init();
    torchFails = false;
    mock('com.svprdga.torchlight/main', (call) async {
      if (call.method == 'enable_torch' && torchFails) {
        throw PlatformException(code: 'enable_torch_error');
      }
      torchCalls.add(call.method);
      return true;
    });
    mock('github.com/aaassseee/screen_brightness', (call) async {
      brightness.add(
        call.method == 'resetApplicationScreenBrightness'
            ? null
            : (call.arguments as Map)['brightness'] as double,
      );
      return null;
    });
    torchLit = true;
    mock('anini.aninitools/screen', (call) async {
      if (call.method == 'keepAwake') awake = call.arguments as bool;
      if (call.method == 'torchOffIn') offIn = call.arguments as int?;
      return call.method == 'torchIsOn' ? torchLit : null;
    });
    await light.turnOff();
    await light.setMode(LightMode.normal);
    light.setAutoOff(null);
    torchCalls.clear();
    brightness.clear();
  });

  testWidgets('a mode change while on ends the old loop and keeps the time', (
    tester,
  ) async {
    light.setAutoOff(5);
    await light.setMode(LightMode.strobe);
    await light.turnOn();
    await tester.pump(const Duration(seconds: 1));
    expect(torchCalls.where((call) => call == 'disable_torch'), isNotEmpty);
    final left = light.timeLeft!;

    await light.setMode(LightMode.normal);
    expect(light.isOn, isTrue);
    expect(torchCalls.last, 'enable_torch');
    expect(light.timeLeft! <= left, isTrue);
    torchCalls.clear();
    await tester.pump(const Duration(seconds: 5));
    expect(torchCalls, isEmpty, reason: 'the strobe must not touch the torch');

    await light.setMode(LightMode.screen);
    expect(torchCalls.last, 'disable_torch');
    expect(brightness, [1.0]);
    await light.turnOff();
    expect(brightness, [1.0, null]);
  });

  testWidgets('the phone stays awake for a light that needs the app', (
    tester,
  ) async {
    await light.turnOn();
    expect(awake, isFalse, reason: 'an Android torch stays on when it locks');
    await light.setMode(LightMode.screen);
    expect(awake, isTrue);
    await light.turnOff();
    expect(awake, isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await light.setMode(LightMode.normal);
    await light.turnOn();
    expect(awake, isTrue);
    await light.turnOff();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on Android the light shows what the torch did meanwhile', (
    tester,
  ) async {
    await light.turnOn();
    torchCalls.clear();
    await leaveApp();
    await returnToApp();
    await tester.pump();
    expect(light.isOn, isTrue);

    torchLit = false;
    await leaveApp();
    await returnToApp();
    await tester.pump();
    expect(light.isOn, isFalse);
    expect(torchCalls, isNot(contains('enable_torch')));
  });

  testWidgets('the phone also counts the auto-off time', (tester) async {
    light.setAutoOff(5);
    expect(offIn, isNull);
    await light.turnOn();
    expect(offIn, 5 * 60 * 1000);
    await light.turnOff();
    expect(offIn, isNull);
  });

  testWidgets('an iPhone gets its torch back, or shows Off', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await light.turnOn();
    await leaveApp();
    torchCalls.clear();
    await returnToApp();
    await tester.pump();
    expect(torchCalls, ['enable_torch']);

    torchFails = true;
    await leaveApp();
    await returnToApp();
    await tester.pump();
    expect(light.isOn, isFalse, reason: 'it must not say On without a torch');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('SOS goes on after an error, and gives up if they do not end', (
    tester,
  ) async {
    final messages = <LightMessage>[];
    addTearDown(light.messages.listen(messages.add).cancel);
    Future<void> wait(int seconds) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await light.setMode(LightMode.sos);
    await light.turnOn();
    await wait(1);
    torchFails = true;
    await wait(3);
    torchFails = false;
    torchCalls.clear();
    await wait(3);
    expect(light.isOn, isTrue);
    expect(torchCalls, contains('enable_torch'));

    torchFails = true;
    await wait(15);
    expect(light.isOn, isFalse);
    expect(messages.single.error, isTrue);
  });

  testWidgets('two quick mode changes start only the last mode', (
    tester,
  ) async {
    await light.turnOn();
    final first = light.setMode(LightMode.sos);
    final second = light.setMode(LightMode.normal);
    await Future.wait([first, second]);
    torchCalls.clear();
    await tester.pump(const Duration(seconds: 10));
    expect(torchCalls, isEmpty);
    expect(light.isOn, isTrue);
    await light.turnOff();
  });

  testWidgets('the strobe flashes as often as it says', (tester) async {
    addTearDown(() => light.setStrobeFrequency(5));
    await light.setMode(LightMode.strobe);
    for (final hertz in [1, 5, 20]) {
      light.setStrobeFrequency(hertz.toDouble());
      await light.turnOn();
      torchCalls.clear();
      for (var i = 0; i < 405; i++) {
        await tester.pump(const Duration(milliseconds: 5));
      }
      final flashes = torchCalls.where((call) => call == 'enable_torch').length;
      expect(flashes, closeTo(2 * hertz, 1), reason: '$hertz Hz for 2 s');
      await light.turnOff();
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('off during a strobe wait keeps the torch off', (tester) async {
    await light.setMode(LightMode.strobe);
    await light.turnOn();
    // The first flash starts at 200 ms and waits 100 ms with the torch off.
    await tester.pump(const Duration(milliseconds: 200));
    expect(torchCalls.last, 'disable_torch');
    await light.turnOff();
    await tester.pump(const Duration(seconds: 1));
    expect(torchCalls.last, 'disable_torch');
    expect(torchCalls.where((call) => call == 'enable_torch'), hasLength(1));
  });

  testWidgets('auto-off counts from turning on, tells it, and stays chosen', (
    tester,
  ) async {
    final messages = <LightMessage>[];
    addTearDown(light.messages.listen(messages.add).cancel);
    light.setAutoOff(5);
    await tester.pump(const Duration(minutes: 6));
    expect(light.timeLeft, isNull);
    await light.turnOn();
    await tester.pump(const Duration(minutes: 4));
    expect(light.isOn, isTrue);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(light.isOn, isFalse);
    expect(torchCalls.last, 'disable_torch');
    expect(messages.single.text, contains('5 min'));
    expect(light.autoOffMinutes, 5);
  });

  testWidgets('a torch error leaves the light off and says so', (tester) async {
    final messages = <LightMessage>[];
    addTearDown(light.messages.listen(messages.add).cancel);
    torchFails = true;
    await light.turnOn();
    await tester.pump();
    expect(light.isOn, isFalse);
    expect(messages.single.error, isTrue);
  });

  test('SOS keeps only what Morse code can send', () {
    light.setSosMessage(' help me! 2 ');
    expect(light.sosMessage, 'HELP ME 2');
    light.setSosMessage('💜');
    expect(light.sosMessage, 'SOS');
    expect(morsePattern('ET E'), [200, 600, 600, 1000, 200, 600]);
  });

  testWidgets('the SOS dialog saves only a text that can flash', (
    tester,
  ) async {
    light.setSosMessage('SOS');
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSosDialog(context),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Reset'), findsNothing);
    await tester.enterText(find.byType(TextField), 'help!');
    await tester.pump();
    expect(find.textContaining('Only A to Z'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(light.sosMessage, 'SOS');
    await tester.enterText(find.byType(TextField), 'help');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(light.sosMessage, 'HELP');
    light.setSosMessage('SOS');
  });

  testWidgets('the light button shows its state, takes a tap while it moves, '
      'and comes to rest', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: const Scaffold(body: Center(child: LightButton())),
      ),
    );
    final button = find.byType(LightButton);
    bool shown() => tester.widget<LightIcon>(find.byType(LightIcon)).on;

    await tester.tap(button);
    await tester.pump();
    expect(shown(), isTrue);
    await tester.pumpAndSettle();

    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(shown(), isFalse);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(light.isOn, isTrue);
    expect(shown(), isTrue);
    await light.turnOff();
    await tester.pumpAndSettle();
    expect(shown(), isFalse);
  });

  testWidgets('the strobe warning comes once, and Cancel keeps the light off', (
    tester,
  ) async {
    await light.setMode(LightMode.strobe);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: const Scaffold(body: Center(child: LightButton())),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await tap(find.byType(LightButton));
    await tap(find.text('Cancel'));
    expect(light.isOn, isFalse);
    expect(Prefs().strobeWarningSeen, isFalse);

    await tap(find.byType(LightButton));
    await tap(find.text('Start'));
    expect(light.isOn, isTrue);
    await tap(find.byType(LightButton));
    expect(light.isOn, isFalse);

    await tap(find.byType(LightButton));
    expect(find.text('Start'), findsNothing);
    expect(light.isOn, isTrue);
    await light.turnOff();
    await tester.pump(const Duration(milliseconds: 100)); // the last flash
  });
}
