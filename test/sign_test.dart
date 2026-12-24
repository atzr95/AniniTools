import 'dart:math' as math;
import 'dart:typed_data';

import 'package:aninitools/data/bitmap_fonts.dart';
import 'package:aninitools/models/text_style_config.dart';
import 'package:aninitools/views/flashlight/concert/concert_settings.dart';
import 'package:aninitools/views/flashlight/concert/sign.dart';
import 'package:aninitools/widgets/text_styles/led_matrix_renderer.dart';
import 'package:aninitools/widgets/text_styles/pixel_retro_renderer.dart';
import 'package:aninitools/widgets/text_styles/stadium_bulb_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the dot styles can show all templates', () {
    for (final template in MessageTemplate.all) {
      expect(
        BitmapFonts.glyphs(template.text).where((c) => !BitmapFonts.has(c)),
        isEmpty,
        reason: template.text,
      );
    }
  });

  testWidgets('a gradient goes from the first to the last letter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = ConcertSettings(onSaveFailed: () async => false)
      ..message = 'HAPPY'
      ..gradientColors = [const Color(0xFFFF0000), const Color(0xFF0000FF)]
      ..colorMode = ColorMode.gradient;
    addTearDown(settings.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(key: key, child: Sign(settings, scrolls: false)),
      ),
    );
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = (await tester.runAsync(() async {
      final image = await box.toImage();
      final bytes = await image.toByteData();
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;
    final lit = [
      for (var x = 0; x < 844; x++)
        for (var y = 0; y < 390; y++)
          if (pixels[(y * 844 + x) * 4] + pixels[(y * 844 + x) * 4 + 2] > 200)
            (pixels[(y * 844 + x) * 4], pixels[(y * 844 + x) * 4 + 2]),
    ];
    expect(lit.first.$1, greaterThan(230), reason: 'red at the left');
    expect(lit.last.$2, greaterThan(230), reason: 'blue at the right');
  });

  testWidgets('a scroll shows a long text from end to end', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = ConcertSettings(onSaveFailed: () async => false)
      ..message = 'HAPPY BIRTHDAY TO YOU AND ALL YOUR FRIENDS';
    addTearDown(settings.dispose);
    for (final style in [
      TextDisplayStyle.ledMatrix,
      TextDisplayStyle.pixel,
      TextDisplayStyle.stadium,
    ]) {
      Future<(double, Offset)> widthAndPlace(ScrollDirection direction) async {
        settings
          ..textStyle = style
          ..scrollDirection = direction;
        await tester.pumpWidget(
          MaterialApp(home: Sign(settings, scrolls: true)),
        );
        await tester.pump();
        // Just before the end of the way.
        final slide = tester.widget<SlideTransition>(
          find.descendant(
            of: find.byType(Sign),
            matching: find.byType(SlideTransition),
          ),
        );
        var last = Offset.infinite;
        for (var i = 0; i < 2000; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final now = slide.position.value;
          if (now.dx > last.dx || now.dy > last.dy) break;
          last = now;
        }
        final painter = tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(Sign),
                matching: find.byType(CustomPaint),
              ),
            )
            .map((paint) => paint.painter)
            .nonNulls
            .first;
        final width = switch (painter) {
          LEDMatrixPainter() => painter.leastWidth,
          PixelRetroPainter() => painter.leastWidth,
          StadiumBulbPainter() => painter.leastWidth,
          _ => throw StateError('$painter'),
        };
        return (width, last);
      }

      final (across, place) = await widthAndPlace(ScrollDirection.horizontal);
      expect(across, greaterThan(390), reason: '$style');
      final rightEnd = 195 + across / 2 + place.dx * 390;
      expect(rightEnd, lessThan(20), reason: '$style');
      final (up, _) = await widthAndPlace(ScrollDirection.vertical);
      expect(up, lessThanOrEqualTo(390), reason: '$style');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a Bulb sign that moves as a picture looks as if drawn', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final settings = ConcertSettings(onSaveFailed: () async => false)
      ..textStyle = TextDisplayStyle.stadium;
    addTearDown(settings.dispose);
    final key = GlobalKey();

    Future<Uint8List> look(Widget child) async {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(key: key, child: child),
        ),
      );
      // A sign learns how far it goes in its first frame.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: 2);
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!.buffer.asUint8List();
      }))!;
    }

    // The long one is wider than the screen.
    const long = 'HAPPY BIRTHDAY TO YOU';
    for (final (text, mode) in [
      ('HEY', ColorMode.solid),
      (long, ColorMode.gradient),
      ('HEY', ColorMode.rainbow),
      (long, ColorMode.rainbow),
    ]) {
      // The change comes when the sign already is a picture.
      await look(Sign(settings, scrolls: true));
      settings
        ..message = text
        ..solidColor = Colors.cyan
        ..colorMode = mode;
      final sign = await look(Sign(settings, scrolls: true));
      final place = tester
          .widget<SlideTransition>(
            find.descendant(
              of: find.byType(Sign),
              matching: find.byType(SlideTransition),
            ),
          )
          .position
          .value;
      expect(place.dx, isNot(0));
      final least = StadiumBulbPainter(
        text: text,
        primaryColor: Colors.cyan,
        config: settings.stadium,
      ).leastWidth;
      // A long text goes further, until its ends have been on screen.
      final travel = math.max(1, (1 + least / 390) / 2);
      final turn = (1 - place.dx / travel) / 2;
      final colors = settings.colors(turn);
      final drawn = await look(
        ColoredBox(
          color: settings.background(turn),
          child: ClipRect(
            child: FractionalTranslation(
              translation: place,
              child: CustomPaint(
                size: Size.infinite,
                painter: StadiumBulbPainter(
                  text: text,
                  primaryColor: colors.first,
                  gradientColors: colors,
                  config: settings.stadium,
                ),
              ),
            ),
          ),
        ),
      );
      var lit = 0, different = 0;
      for (var i = 0; i < drawn.length; i++) {
        if (i % 4 != 3 && drawn[i] > 60) lit++;
        if ((drawn[i] - sign[i]).abs() > 24) different++;
      }
      expect(lit, greaterThan(500), reason: '$text $mode');
      // In a rainbow the glow also covers the sockets beside it, and the unlit
      // bulbs have the warm colour of the lit ones.
      final allowed = mode == ColorMode.rainbow ? .1 : .025;
      expect(different / lit, lessThan(allowed), reason: '$text $mode');

      // The glow goes on past the edge of the sign, which is on screen now. A
      // long text has a wider picture, so its edge is not there.
      if (text == long) continue;
      final edge = ((1 + place.dx) * 780).ceil();
      var glow = 0, missing = 0;
      for (var y = 0; y < 400; y++) {
        for (var x = edge; x < edge + 8; x++) {
          for (var i = (y * 780 + x) * 4, part = 0; part < 3; part++) {
            glow += (drawn[i + part] - drawn[part]).abs();
            missing += (drawn[i + part] - sign[i + part]).abs();
          }
        }
      }
      expect(glow, greaterThan(0), reason: '$text $mode');
      expect(missing / glow, lessThan(.3), reason: '$text $mode');
    }
  });
}
