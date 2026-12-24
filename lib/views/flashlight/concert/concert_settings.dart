import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/bitmap_fonts.dart';
import '../../../models/text_style_config.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/text_styles/seven_segment_renderer.dart';

// All of these are saved by their index: only add at the end.
enum ScrollDirection { horizontal, vertical }

enum ColorMode { solid, gradient, rainbow }

enum EffectMode { none, pulse, sparkle }

enum ScreenOrientation { auto, portrait, landscape }

class MessageTemplate {
  final String text;
  final Color solidColor;
  final List<Color> gradientColors;

  const MessageTemplate(this.text, this.solidColor, this.gradientColors);

  Map<String, dynamic> toJson() => {
    'text': text,
    'solidColor': solidColor.toARGB32(),
    'gradientColors': gradientColors.map((c) => c.toARGB32()).toList(),
  };

  factory MessageTemplate.fromJson(Map<String, dynamic> json) =>
      MessageTemplate(
        json['text'] as String,
        Color(json['solidColor'] as int),
        [for (final c in json['gradientColors'] as List) Color(c as int)],
      );

  static const all = [
    MessageTemplate('MARRY ME 💍', Colors.white, [Colors.red, Colors.pink]),
    MessageTemplate('HAPPY BIRTHDAY 🎂', Colors.yellow, [
      Colors.orange,
      Colors.yellow,
      Colors.pink,
    ]),
    MessageTemplate('I ❤️ MUSIC', Colors.red, [
      Colors.red,
      Colors.pink,
      Colors.purple,
    ]),
    MessageTemplate('PARTY 🎉', Colors.cyan, [
      Colors.cyan,
      Colors.purple,
      Colors.pink,
    ]),
    MessageTemplate('💜', Colors.purple, [Colors.purple, Colors.pink]),
    MessageTemplate('STAR 🌟', Colors.amber, [Colors.amber, Colors.orange]),
    MessageTemplate('DANCE 💃', Colors.pink, [
      Colors.pink,
      Colors.purple,
      Colors.blue,
    ]),
    MessageTemplate('LIT 🔥', Colors.orange, [
      Colors.red,
      Colors.orange,
      Colors.yellow,
    ]),
    MessageTemplate('LOVE YOU ❤️', Colors.red, [Colors.red, Colors.pink]),
    MessageTemplate('BEST NIGHT EVER ✨', Colors.white, [
      Colors.blue,
      Colors.purple,
      Colors.pink,
    ]),
  ];
}

/// Change a value only inside [change], so the preview shows it and it saves.
class ConcertSettings extends ChangeNotifier {
  ConcertSettings({required this.onSaveFailed});

  /// True tries the save again.
  final Future<bool> Function() onSaveFailed;

  String message = 'I ❤️ MUSIC';
  ScrollDirection scrollDirection = ScrollDirection.horizontal;
  double scrollSpeed = 1;
  double fontSize = 72;

  /// No screen changes it, but older versions saved it.
  FontWeight fontWeight = FontWeight.bold;

  ColorMode colorMode = ColorMode.solid;
  Color solidColor = Colors.white;
  List<Color> gradientColors = [Colors.purple, Colors.pink, Colors.orange];
  Color backgroundColor = Colors.black;
  bool useCustomBackground = false;
  EffectMode effectMode = EffectMode.none;

  TextDisplayStyle textStyle = TextDisplayStyle.normal;
  LEDMatrixConfig led = const LEDMatrixConfig();
  NeonGlowConfig neon = const NeonGlowConfig();
  SevenSegmentConfig sevenSegment = const SevenSegmentConfig();
  PixelRetroConfig pixel = const PixelRetroConfig();
  StadiumBulbConfig stadium = const StadiumBulbConfig();

  bool beatSync = false;

  /// The most flashes in a second.
  double strobeFrequency = 2;

  /// 0 for loud beats only, 1 for quiet ones too.
  double beatSensitivity = .5;
  ScreenOrientation orientation = ScreenOrientation.auto;

  List<MessageTemplate> favorites = [];

  /// The styles with dots and segments have a small font of their own.
  bool _shows(String character) => switch (textStyle) {
    TextDisplayStyle.normal || TextDisplayStyle.neon => true,
    TextDisplayStyle.sevenSegment => BitmapFonts.glyphs(
      character,
    ).every(SevenSegmentData.has),
    _ => BitmapFonts.glyphs(character).every(BitmapFonts.has),
  };

  /// What the style can show, without holes for the rest.
  String get shownMessage {
    final shown = message.characters.where(_shows).join();
    return shown == message
        ? message
        : shown.replaceAll(RegExp(' +'), ' ').trim();
  }

  Set<String> get lostCharacters =>
      message.characters.where((character) => !_shows(character)).toSet();

  /// [turn], 0 to 1, moves the rainbow.
  List<Color> colors([double turn = 0]) => switch (colorMode) {
    ColorMode.solid => [solidColor],
    ColorMode.gradient => gradientColors,
    ColorMode.rainbow => [
      for (var i = 0; i < 6; i++)
        HSVColor.fromAHSV(1, (turn * 360 + i * 60) % 360, 1, 1).toColor(),
    ],
  };

  Color background([double turn = 0]) => colorMode == ColorMode.rainbow
      ? HSVColor.fromAHSV(1, turn * 360 % 360, .3, .2).toColor()
      : useCustomBackground
      ? backgroundColor
      : AppColors.stage;

  /// The first colour of the sign, light enough for a button with dark words.
  Color get accent {
    var color = colors().first;
    if (color.computeLuminance() < .05) return AppColors.text;
    while (color.computeLuminance() < .24) {
      color = Color.lerp(color, AppColors.text, .1)!;
    }
    return color;
  }

  Timer? _saveSoon;
  Future<void> _writes = Future.value();
  bool _disposed = false;

  /// The save waits for a pause, so a slider or typing saves once.
  void change(VoidCallback set) {
    set();
    notifyListeners();
    _saveSoon?.cancel();
    _saveSoon = Timer(const Duration(milliseconds: 300), _save);
  }

  @override
  void dispose() {
    if (_saveSoon?.isActive ?? false) {
      _saveSoon!.cancel();
      _save();
    }
    _disposed = true;
    super.dispose();
  }

  void apply(MessageTemplate template) => change(() {
    message = template.text;
    if (template.gradientColors.length > 1) {
      colorMode = ColorMode.gradient;
      gradientColors = template.gradientColors;
    } else {
      colorMode = ColorMode.solid;
      solidColor = template.solidColor;
    }
  });

  bool isFavorite(MessageTemplate template) =>
      favorites.any((favorite) => favorite.text == template.text);

  /// A favourite shows as one only after it is saved.
  Future<void> toggleFavorite(MessageTemplate template) {
    final remove = isFavorite(template);
    return _queue((prefs) {
      final next = [
        ...favorites.where((favorite) => favorite.text != template.text),
        if (!remove) template,
      ];
      return (
        [
          prefs.setStringList('concert_favorites', [
            for (final favorite in next) jsonEncode(favorite.toJson()),
          ]),
        ],
        () {
          favorites = next;
          if (!_disposed) notifyListeners();
        },
      );
    });
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    // Skips one saved value that cannot be read. An error here would leave the
    // rest at its default, and the next save would write that over it.
    T? tryRead<T>(T? Function() read) {
      try {
        return read();
      } catch (error) {
        debugPrint('Skipped a saved concert value: $error');
        return null;
      }
    }

    T? config<T>(String key, T Function(Map<String, dynamic>) read) =>
        tryRead(() {
          final json = prefs.getString(key);
          return json == null ? null : read(jsonDecode(json));
        });

    T choice<T>(String key, List<T> values, [int start = 0]) =>
        values.elementAtOrNull(prefs.getInt(key) ?? start) ?? values[start];

    Color? color(String key) => switch (prefs.getInt(key)) {
      final value? => Color(value),
      null => null,
    };

    message = prefs.getString('concert_message') ?? message;
    scrollDirection = choice(
      'concert_scroll_direction',
      ScrollDirection.values,
    );
    scrollSpeed = prefs.getDouble('concert_scroll_speed') ?? scrollSpeed;
    fontSize = prefs.getDouble('concert_font_size') ?? fontSize;
    fontWeight = choice('concert_font_weight', FontWeight.values, 7);
    colorMode = choice('concert_color_mode', ColorMode.values);
    solidColor = color('concert_solid_color') ?? solidColor;
    final gradient = tryRead(
      () => [
        for (final value in jsonDecode(
          prefs.getString('concert_gradient_colors') ?? '[]',
        ))
          Color(value as int),
      ],
    );
    if (gradient != null && gradient.isNotEmpty) gradientColors = gradient;
    effectMode = choice('concert_effect_mode', EffectMode.values);
    textStyle = choice('concert_text_style', TextDisplayStyle.values);
    led = config('concert_led_config', LEDMatrixConfig.fromJson) ?? led;
    neon = config('concert_neon_config', NeonGlowConfig.fromJson) ?? neon;
    sevenSegment =
        config('concert_seven_segment_config', SevenSegmentConfig.fromJson) ??
        sevenSegment;
    pixel = config('concert_pixel_config', PixelRetroConfig.fromJson) ?? pixel;
    stadium =
        config('concert_stadium_config', StadiumBulbConfig.fromJson) ?? stadium;
    beatSync = prefs.getBool('concert_beat_sync') ?? beatSync;
    strobeFrequency =
        prefs.getDouble('concert_strobe_frequency') ?? strobeFrequency;
    beatSensitivity =
        prefs.getDouble('concert_beat_sensitivity') ?? beatSensitivity;
    orientation = choice('concert_orientation', ScreenOrientation.values);
    backgroundColor = color('concert_background_color') ?? backgroundColor;
    useCustomBackground =
        prefs.getBool('concert_use_custom_background') ?? useCustomBackground;
    favorites = [
      for (final json in prefs.getStringList('concert_favorites') ?? <String>[])
        ?tryRead(() => MessageTemplate.fromJson(jsonDecode(json))),
    ];
    notifyListeners();
  }

  // shortcut: settings can save partly; use one stored snapshot if all-or-nothing saves are needed.
  Future<void> _save() => _queue(
    (prefs) => (
      [
        prefs.setString('concert_message', message),
        prefs.setInt('concert_scroll_direction', scrollDirection.index),
        prefs.setDouble('concert_scroll_speed', scrollSpeed),
        prefs.setDouble('concert_font_size', fontSize),
        // Keep the stored index compatible with FontWeight.values on load.
        prefs.setInt('concert_font_weight', fontWeight.value ~/ 100 - 1),
        prefs.setInt('concert_color_mode', colorMode.index),
        prefs.setInt('concert_solid_color', solidColor.toARGB32()),
        prefs.setString(
          'concert_gradient_colors',
          jsonEncode([for (final color in gradientColors) color.toARGB32()]),
        ),
        prefs.setInt('concert_effect_mode', effectMode.index),
        prefs.setInt('concert_text_style', textStyle.index),
        prefs.setString('concert_led_config', jsonEncode(led.toJson())),
        prefs.setString('concert_neon_config', jsonEncode(neon.toJson())),
        prefs.setString(
          'concert_seven_segment_config',
          jsonEncode(sevenSegment.toJson()),
        ),
        prefs.setString('concert_pixel_config', jsonEncode(pixel.toJson())),
        prefs.setString('concert_stadium_config', jsonEncode(stadium.toJson())),
        prefs.setBool('concert_beat_sync', beatSync),
        prefs.setDouble('concert_strobe_frequency', strobeFrequency),
        prefs.setDouble('concert_beat_sensitivity', beatSensitivity),
        prefs.setInt('concert_orientation', orientation.index),
        prefs.setInt('concert_background_color', backgroundColor.toARGB32()),
        prefs.setBool('concert_use_custom_background', useCustomBackground),
      ],
      null,
    ),
  );

  /// One save after the other, so two quick taps keep both and only one failure
  /// is told at a time.
  Future<void> _queue(
    (List<Future<bool>>, VoidCallback?) Function(SharedPreferences prefs) start,
  ) => _writes = _writes.then((_) async {
    final prefs = await SharedPreferences.getInstance();
    do {
      final (writes, done) = start(prefs);
      try {
        if ((await Future.wait(writes)).contains(false)) {
          throw StateError('Preference write failed');
        }
        done?.call();
        return;
      } catch (error) {
        debugPrint('Failed to save the concert settings: $error');
        // The plugin changes its cache before the native write has succeeded.
        try {
          await prefs.reload();
        } catch (reloadError) {
          debugPrint('Could not reload preferences: $reloadError');
        }
      }
    } while (!_disposed && await onSaveFailed());
  });
}
