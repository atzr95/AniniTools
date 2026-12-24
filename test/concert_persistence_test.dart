import 'package:aninitools/models/prefs.dart';
import 'package:aninitools/views/flashlight/concert/concert_show.dart';
import 'package:aninitools/views/flashlight/concert_mode_screen.dart';
import 'package:aninitools/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'background.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final stored = <String, Object>{};
  var failWrites = false;
  var throwWrites = false;
  int? writesBeforeInterruption;
  var writeCount = 0;

  setUp(() async {
    stored.clear();
    failWrites = throwWrites = false;
    writesBeforeInterruption = null;
    writeCount = 0;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/shared_preferences'),
      (call) async {
        if (call.method == 'getAll') return Map<String, Object>.of(stored);
        if (writesBeforeInterruption != null &&
            writeCount++ >= writesBeforeInterruption!) {
          return false;
        }
        if (throwWrites) throw PlatformException(code: 'WRITE_FAILED');
        if (failWrites) return false;
        final arguments = call.arguments as Map;
        stored[arguments['key'] as String] = arguments['value'] as Object;
        return true;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );
    await (await SharedPreferences.getInstance()).reload();
    await Prefs().init();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ConcertModeScreen()));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  void phone(WidgetTester tester, Size size, {double text = 1}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('the show fills the long side and never breaks a word', (
    tester,
  ) async {
    const word = 'CONGRATULATIONS';
    stored['flutter.concert_message'] = word;
    stored['flutter.concert_font_size'] = 144.0;
    await (await SharedPreferences.getInstance()).reload();
    phone(tester, const Size(390, 844));
    await open(tester);
    await tapText(tester, 'Start');
    final sign = find.descendant(
      of: find.byType(ConcertShow),
      matching: find.text(word),
    );
    expect(tester.getRect(sign).height, greaterThan(844 * .8));
    expect(
      tester.getSize(sign).height,
      lessThan(tester.widget<Text>(sign).style!.fontSize! * 2),
    );
    await close(tester);
  });

  Future<void> openTemplates(WidgetTester tester) async {
    phone(tester, const Size(390, 900));
    await open(tester);
    await tapText(tester, 'Templates');
  }

  Finder stars({required bool on}) => find.byWidgetPredicate(
    (widget) => widget is RoundIconButton && widget.selected == on,
  );

  // One test, and the first: the recorder plugin has a global lock that does not
  // work again in the fake time of a second test.
  testWidgets('the beat warns once, keeps the highest rate and says why not', (
    tester,
  ) async {
    late String recorder;
    final torch = <String>[];
    var allowed = true;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('github.com/aaassseee/screen_brightness'),
      (call) async => call.method.startsWith('get') ? .5 : null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.svprdga.torchlight/main'),
      (call) async {
        torch.add(call.method);
        return true;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (call) async {
        if (call.method == 'create') {
          recorder = call.arguments['recorderId'];
          for (final name in ['events', 'eventsRecord']) {
            messenger.setMockMethodCallHandler(
              MethodChannel('com.llfbandit.record/$name/$recorder'),
              (_) async => null,
            );
          }
        }
        return call.method == 'hasPermission' ? allowed : null;
      },
    );
    Future<void> hear(int level, int chunks) async {
      for (var i = 0; i < chunks; i++) {
        await messenger.handlePlatformMessage(
          'com.llfbandit.record/eventsRecord/$recorder',
          const StandardMethodCodec().encodeSuccessEnvelope(
            Uint8List(64)..fillRange(0, 64, level),
          ),
          (_) {},
        );
      }
      await tester.pump(const Duration(milliseconds: 20));
    }

    stored['flutter.concert_beat_sync'] = true;
    await (await SharedPreferences.getInstance()).reload();
    await open(tester);
    await tapText(tester, 'Start');
    expect(find.text('Flashing light'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.byType(AppSlider), findsNothing);
    await tapText(tester, 'Follow the beat');
    await tapText(tester, 'Start');
    expect(find.byType(AppSlider), findsOneWidget);
    await tapText(tester, 'Stop');
    await tapText(tester, 'Start');
    expect(find.text('Flashing light'), findsNothing);

    // Two flashes in a second at most.
    await hear(0x40, 1);
    expect(torch, ['enable_torch']);
    await hear(0, 3);
    expect(torch.last, 'disable_torch');
    await hear(0x40, 1);
    expect(torch, hasLength(2));
    await tester.pump(const Duration(milliseconds: 500));
    expect(torch.last, 'enable_torch');

    // In the background it does not listen, and it goes on after that. The
    // recorder waits for real and for fake time by turns.
    Future<void> settleRecorder() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await leaveApp();
    await settleRecorder();
    expect(torch.last, 'disable_torch');
    await hear(0x40, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(torch.last, 'disable_torch');
    await returnToApp();
    await settleRecorder();
    await hear(0x40, 1);
    await tester.pump(const Duration(milliseconds: 500));
    expect(torch.last, 'enable_torch');
    await tapText(tester, 'Stop');
    expect(torch.last, 'disable_torch');

    allowed = false;
    await tapText(tester, 'Start');
    expect(find.textContaining('Microphone access needed'), findsOneWidget);
    expect(find.byType(AppSlider), findsNothing);
    await tapText(tester, 'Stop');
    // The choice of the person stays for the next time, also after a save.
    await tester.enterText(find.byType(TextField), 'HEY');
    await settle(tester);
    expect(stored['flutter.concert_message'], 'HEY');
    expect(stored['flutter.concert_beat_sync'], true);
    await close(tester);
  });

  testWidgets('failed favorite save keeps saved state and allows retry', (
    tester,
  ) async {
    await openTemplates(tester);
    failWrites = true;
    await tester.tap(stars(on: false).first);
    await settle(tester);
    expect(find.text('Could not save changes'), findsOneWidget);
    expect(stars(on: true), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('concert_favorites'), isNull);
    failWrites = false;
    await tapText(tester, 'Try again');
    expect(find.text('Could not save changes'), findsNothing);
    expect(stars(on: true), findsOneWidget);
    await prefs.reload();
    expect(prefs.getStringList('concert_favorites'), hasLength(1));
    await close(tester);
  });

  testWidgets('failed removal preserves the favorite after a thrown write', (
    tester,
  ) async {
    await openTemplates(tester);
    await tester.tap(stars(on: false).first);
    await settle(tester);
    throwWrites = true;
    await tester.tap(stars(on: true));
    await settle(tester);
    expect(find.text('Could not save changes'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('concert_favorites'), hasLength(1));
    await tapText(tester, 'Cancel');
    expect(stars(on: true), findsOneWidget);
    throwWrites = false;
    await tester.tap(stars(on: true));
    await settle(tester);
    expect(stars(on: true), findsNothing);
    await prefs.reload();
    expect(prefs.getStringList('concert_favorites'), isEmpty);
    await close(tester);
  });

  testWidgets('failed settings save shows an error and can be retried', (
    tester,
  ) async {
    await open(tester);
    failWrites = true;
    await tester.enterText(find.byType(TextField), 'NEW');
    await settle(tester);
    expect(find.text('Could not save changes'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('concert_message'), isNull);
    await tapText(tester, 'Cancel');
    failWrites = false;
    await tester.enterText(find.byType(TextField), 'NEWER');
    await settle(tester);
    await prefs.reload();
    expect(prefs.getString('concert_message'), 'NEWER');
    await close(tester);
  });

  testWidgets('a change is saved when the screen closes at once', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'NEW');
    await close(tester);
    expect(stored['flutter.concert_message'], 'NEW');
  });

  testWidgets('two favorite taps before a redraw keep both items', (
    tester,
  ) async {
    await openTemplates(tester);
    final buttons = tester.widgetList<RoundIconButton>(stars(on: false));
    for (final button in buttons.take(2).toList()) {
      button.onPressed!();
    }
    await settle(tester);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(prefs.getStringList('concert_favorites'), hasLength(2));
    await close(tester);
  });

  testWidgets('partly saved settings remain readable after restart', (
    tester,
  ) async {
    // Stop after every write of a save. It has 21 keys, so 22 stops nothing.
    for (var cut = 0; cut <= 22; cut++) {
      stored.clear();
      writeCount = 0;
      writesBeforeInterruption = cut;
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      await open(tester);
      await tester.enterText(find.byType(TextField), 'NEW');
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'save boundary $cut');
      if (find.text('Cancel').evaluate().isNotEmpty) {
        await tapText(tester, 'Cancel');
      }
      await close(tester);
      writesBeforeInterruption = null;
      await prefs.reload();
      await open(tester);
      expect(tester.takeException(), isNull, reason: 'restart boundary $cut');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        cut == 0 ? 'I ❤️ MUSIC' : 'NEW',
      );
      await close(tester);
    }
  });

  testWidgets('one unreadable value does not lose the others', (tester) async {
    stored.addAll({
      'flutter.concert_message': 'ENCORE',
      'flutter.concert_text_style': 99,
      'flutter.concert_led_config': 'broken',
      'flutter.concert_gradient_colors': '["red"]',
      'flutter.concert_favorites': [
        '{"text":"MINE","solidColor":4294198070,"gradientColors":[4294198070]}',
        'broken',
      ],
    });
    await (await SharedPreferences.getInstance()).reload();
    await openTemplates(tester);
    expect(find.text('MINE'), findsOneWidget);
    await tester.tap(stars(on: false).first);
    await settle(tester);
    expect(stored['flutter.concert_favorites'], hasLength(2));
    expect(stored['flutter.concert_message'], 'ENCORE');
    await close(tester);
  });

  testWidgets('settings saved by 1.1.10 load and are saved the same', (
    tester,
  ) async {
    // Another value than the default for every key.
    final old = <String, Object>{
      'concert_message': 'ENCORE',
      'concert_scroll_direction': 1,
      'concert_scroll_speed': 2.25,
      'concert_font_size': 96.0,
      'concert_font_weight': 6,
      'concert_color_mode': 1,
      'concert_solid_color': 0xFF45B7D1,
      'concert_gradient_colors': '[4294198070,4280391411]',
      'concert_effect_mode': 2,
      'concert_text_style': 4,
      'concert_led_config':
          '{"dotSize":2,"dotShape":1,"unlitOpacity":0.05,"useEmojiColors":false}',
      'concert_neon_config':
          '{"intensity":2,"glowColor":4294198070,"flickerMode":1,"pulseGlow":true}',
      'concert_seven_segment_config':
          '{"style":0,"thickness":2,"offSegmentOpacity":0.2}',
      'concert_pixel_config':
          '{"pixelSize":3,"showScanlines":false,"scanlineOpacity":0.5,"showCrtCurve":true,"chromaShift":true}',
      'concert_stadium_config':
          '{"bulbSize":3,"bulbSpacing":2,"unlitOpacity":0.2,"showGlow":false,"glowIntensity":0.4,"showSocket":false,"warmTint":false}',
      'concert_beat_sync': true,
      'concert_strobe_frequency': 7.5,
      'concert_beat_sensitivity': 0.8,
      'concert_orientation': 2,
      'concert_background_color': 0xFF102040,
      'concert_use_custom_background': true,
    };
    stored.addAll({
      for (final MapEntry(:key, :value) in old.entries) 'flutter.$key': value,
    });
    await (await SharedPreferences.getInstance()).reload();
    phone(tester, const Size(390, 844));
    await open(tester);
    await tester.enterText(find.byType(TextField), 'AGAIN');
    await settle(tester);
    expect(stored, {
      for (final MapEntry(:key, :value) in old.entries) 'flutter.$key': value,
      'flutter.concert_message': 'AGAIN',
    });
    await close(tester);
  });

  for (final (size, text) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 2.0),
    (const Size(390, 844), 2.0),
  ]) {
    testWidgets('nothing overflows at ${size.width} with text $text', (
      tester,
    ) async {
      phone(tester, size, text: text);
      await open(tester);
      for (final style in [
        'Normal',
        'LED',
        'Neon',
        '7-segment',
        'Pixel',
        'Bulb',
      ]) {
        await tapText(tester, style);
        await tapText(tester, 'Motion and size');
        expect(tester.takeException(), isNull, reason: style);
        await tapText(tester, 'Done');
      }
      await tapText(tester, 'Start');
      expect(tester.takeException(), isNull, reason: 'show');
      await tapText(tester, 'Stop');
      await close(tester);
    });
  }
}
