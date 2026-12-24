import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import 'page_motion.dart';

abstract final class AppColors {
  static const background = Color(0xFF1E2023);
  static const surface = Color(0xFF2A2D31);
  static const raised = Color(0xFF3E4349);
  static const raisedPressed = Color(0xFF535860);
  static const line = Color(0xFF3A3E44);
  static const control = Color(0xFF8A9199);
  static const stage = Color(0xFF000000);
  static const scrim = Color(0x99000000);

  static const text = Color(0xFFEEF0F2);
  static const textMuted = Color(0xFFA9AFB6);

  static const light = Color(0xFFF2CF5B);
  static const lightOff = Color(0xFF2E2A28);
  static const onActive = Color(0xFF1E2023);

  /// Good and bad always come with an icon and a word, not colour alone.
  static const good = Color(0xFF7FD39A);
  static const goodOnFill = Color(0xFFA9FBC0);

  /// Darker than [good]: a white needle stands on it.
  static const goodZone = Color(0xFF2F9A5B);
  static const bad = Color(0xFFFF8577);
  static const onFill = Color(0xFFFFFFFF);

  static const redLight = Color(0xFFFF1A0A);
  static const redText = Color(0xFFFF7A6B);

  static const screenLight = [
    (Color(0xFFFFFFFF), 'White'),
    (Color(0xFFFFD9A0), 'Warm'),
    (Color(0xFFCFE3FF), 'Cool'),
    (Color(0xFFFFB3CF), 'Pink'),
  ];

  static const sign = [
    (Color(0xFFFFFFFF), 'White'),
    (Color(0xFFFF5A4F), 'Red'),
    (Color(0xFFFF9D3C), 'Orange'),
    (Color(0xFFFFE14D), 'Yellow'),
    (Color(0xFF5FE08A), 'Green'),
    (Color(0xFF55D6F0), 'Cyan'),
    (Color(0xFF6F9BFF), 'Blue'),
    (Color(0xFFFF7BC4), 'Pink'),
  ];

  static const signGround = [
    (stage, 'Black'),
    ...sign,
    (Color(0xFFB381F5), 'Purple'),
  ];
}

abstract final class AppSpace {
  static const hair = 4.0;
  static const tight = 8.0;
  static const tile = 12.0;
  static const item = 16.0;
  static const group = 24.0;
  static const section = 32.0;
  static const major = 48.0;
}

abstract final class AppRadius {
  static const control = 16.0;
  static const tile = 20.0;
  static const sheet = 28.0;
}

abstract final class AppSize {
  static const touch = 48.0;
  static const button = 56.0;
  static const iconList = 20.0;
  static const icon = 24.0;
  static const iconLight = 64.0;
  static const chip = 40.0;

  /// The light button on a lit screen, smaller so more light gets out.
  static const lightLit = 160.0;

  static const optionLabel = 88.0;
  static const optionValue = 56.0;

  static const pageMax = 900.0;
  static const sheetMax = 560.0;
  static const columnMax = 480.0;
}

/// The light itself never waits for motion.
abstract final class AppMotion {
  static const press = Duration(milliseconds: 100);
  static const small = Duration(milliseconds: 180);
  static const time = Duration(milliseconds: 260);

  /// [open], [close] and [grow]: a tile grows into its tool, and back.
  static const open = Duration(milliseconds: 440);
  static const close = Duration(milliseconds: 320);
  static const grow = Cubic(.32, .72, 0, 1);

  static const fade = Duration(milliseconds: 150);
  static const curve = Cubic(.3, .7, .2, 1);

  /// True when the phone asks for less motion: use [fade], do not move.
  static bool less(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

abstract final class AppText {
  static const _digits = [FontFeature.tabularFigures()];

  static const label = TextStyle(
    fontSize: 13,
    height: 16 / 13,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    fontFeatures: _digits,
  );
  static const body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.text,
    fontFeatures: _digits,
  );
  static const value = TextStyle(
    fontSize: 20,
    height: 24 / 20,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.text,
    fontFeatures: _digits,
  );
  static const title = TextStyle(
    fontSize: 32,
    height: 40 / 32,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.text,
    fontFeatures: _digits,
  );

  static final bodyMuted = body.copyWith(color: AppColors.textMuted);
  static final bodyStrong = body.copyWith(fontWeight: FontWeight.w500);

  static TextStyle answer(BuildContext context) =>
      _huge(AppLayout.of(context).answer);

  /// As large as "179.12345° W" fits.
  static TextStyle coordinates(BuildContext context) {
    final size = AppLayout.of(context).coordinates;
    return _huge(size).copyWith(height: (size + (size > 48 ? 16 : 8)) / size);
  }

  static TextStyle _huge(double size) => TextStyle(
    fontSize: size,
    height: 1,
    letterSpacing: -.02 * size,
    fontWeight: FontWeight.w500,
    color: AppColors.text,
    fontFeatures: _digits,
  );
}

class AppLayout {
  AppLayout._(this.wide, this.short, this.screen, EdgeInsets safe)
    : top = math.max(safe.top, wide ? 32 : 24),
      bottom = math.max(safe.bottom, wide ? 24 : 16);

  factory AppLayout.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= wideFrom;
    return AppLayout._(
      wide,
      !wide && size.height < 790,
      size,
      // Not paddingOf: that loses the home bar while a keyboard is open, and
      // the page behind a dialog would move.
      MediaQuery.viewPaddingOf(context),
    );
  }

  static const wideFrom = 700.0;

  final bool wide, short;
  final Size screen;
  final double top, bottom;

  double get edge => wide
      ? 32
      : short
      ? 16
      : 24;

  double get content => math.min(screen.width, AppSize.pageMax) - 2 * edge;

  double get answer => wide
      ? 112
      : short
      ? 56
      : 72;
  double get coordinates => wide
      ? 88
      : short
      ? 40
      : 48;

  double get _column => (content - AppSpace.major) / 2;

  /// On a tablet the light with its options is as high as four tile rows, and
  /// the tiles of Light go on beside the fifth.
  double get lightArea => 4 * tile + 3 * tileGap;

  /// On a tablet the option row must fit under it, and the same space above it.
  double get light => wide
      ? math.min(
          _column,
          lightArea - 3 * (AppSize.touch + AppSpace.group) - slim,
        )
      : short
      ? (screen.height - 436 - top - bottom).clamp(160, 240)
      : (screen.height - 509 - top - bottom).clamp(200, 240);

  /// The five tile rows of Sensors fit the page from 390x844 up. On a short
  /// phone a tile is cut, a sign that the page scrolls.
  double get tile => wide
      ? math.max(
          104,
          math.min(
            (_column - tileGap) / 2,
            (screen.height -
                    top -
                    bottom -
                    AppSpace.tight -
                    AppSize.touch -
                    headingGap -
                    5 * tileGap -
                    slim) /
                5,
          ),
        )
      : ((_tileRoom - AppSpace.group) / 5).clamp(104, 132);
  double get tileGap =>
      wide || screen.height >= 844 ? AppSpace.tile : AppSpace.tight;

  /// Gets smaller before the page must scroll for a few pixels.
  double get headingGap => wide || short
      ? AppSpace.group
      : const [AppSpace.group, AppSpace.item].firstWhere(
          (gap) => _tileRoom - 5 * tile >= gap,
          orElse: () => AppSpace.tight,
        );

  /// What the page switch, the heading, the last row and the gaps leave.
  double get _tileRoom =>
      screen.height -
      top -
      bottom -
      AppSize.button -
      2 * AppSize.touch -
      5 * tileGap -
      AppSpace.item;

  /// The Spirit level and Compass tiles on Light, [dial] the picture in them.
  double get glance => wide
      ? tile
      : short
      ? 80
      : 108;
  double get dial => wide
      ? tile * .42
      : short
      ? 40
      : 56;

  double get slim => short ? 48 : 56;
}

bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 21;

/// Keeps text that is 32 px already below the size where its words break.
class TitleScale extends StatelessWidget {
  const TitleScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: child);
}

/// [t] is the part of [a], as in CSS color-mix().
Color _mix(Color a, double t, Color b) => Color.lerp(b, a, t)!;

/// The page in dark grey, or in the colour of the tool that fills the screen.
/// Sheets are always dark grey.
@immutable
class Ground extends ThemeExtension<Ground> {
  const Ground._({
    required this.page,
    required this.surface,
    required this.raised,
    required this.line,
    required this.control,
    required this.muted,
    required this.good,
  });

  /// Darker than the tile, so white on it stays readable at night.
  factory Ground.of(Color fill) {
    final page = _mix(fill, .82, AppColors.stage);
    Color light(double t) => _mix(AppColors.onFill, t, page);
    return Ground._(
      page: page,
      surface: _mix(AppColors.stage, .26, page),
      raised: light(.16),
      line: light(.22),
      control: light(.62),
      muted: light(.82),
      good: AppColors.goodOnFill,
    );
  }

  static const dark = Ground._(
    page: AppColors.background,
    surface: AppColors.surface,
    raised: AppColors.raised,
    line: AppColors.line,
    control: AppColors.control,
    muted: AppColors.textMuted,
    good: AppColors.good,
  );

  static Ground around(BuildContext context) =>
      Theme.of(context).extension<Ground>() ?? dark;

  final Color page, surface, raised, line, control, muted, good;

  @override
  Ground copyWith() => this;

  @override
  Ground lerp(Ground? other, double t) => t < .5 ? this : other ?? this;
}

@immutable
class InstrumentColors {
  const InstrumentColors({
    required this.page,
    required this.dial,
    required this.well,
    required this.ink,
    required this.tick,
    required this.ghost,
    required this.line,
    required this.text,
    required this.muted,
    required this.good,
  });

  factory InstrumentColors.onFillOf(Color accent, Color fill) =>
      InstrumentColors(
        page: fill,
        dial: fill,
        well: fill,
        ink: _mix(accent, .25, AppColors.onFill),
        tick: _mix(AppColors.onFill, .72, fill),
        ghost: _mix(AppColors.onFill, .28, fill),
        line: _mix(AppColors.onFill, .24, fill),
        text: AppColors.onFill,
        muted: _mix(AppColors.onFill, .92, fill),
        good: AppColors.goodOnFill,
      );

  factory InstrumentColors.onGround(Color accent, Ground ground) {
    final page = ground.page;
    Color light(double t) => _mix(AppColors.onFill, t, page);
    return InstrumentColors(
      page: page,
      dial: _mix(AppColors.stage, .14, page),
      well: _mix(AppColors.stage, .34, page),
      ink: _mix(accent, .45, AppColors.onFill),
      tick: light(.66),
      ghost: light(.24),
      line: light(.22),
      text: AppColors.onFill,
      muted: light(.86),
      good: AppColors.goodOnFill,
    );
  }

  factory InstrumentColors.onPage([Color ink = AppColors.text]) =>
      InstrumentColors(
        page: AppColors.background,
        dial: AppColors.background,
        well: AppColors.background,
        ink: ink,
        tick: AppColors.control,
        ghost: AppColors.raised,
        line: AppColors.line,
        text: AppColors.text,
        muted: AppColors.textMuted,
        good: AppColors.good,
      );

  /// [well] is the deep rim of a dial, [ink] a chart line or a lit band,
  /// [ghost] a scale without a reading, [line] the grid.
  final Color page, dial, well, ink, tick, ghost, line, text, muted, good;

  Color get area => ink.withValues(alpha: .22);

  @override
  bool operator ==(Object other) =>
      other is InstrumentColors &&
      other.well == well &&
      other.ink == ink &&
      other.tick == tick &&
      other.line == line;

  @override
  int get hashCode => Object.hash(well, ink, tick, line);
}

/// The font is made by design/assets/icons/build.py.
abstract final class ToolIcons {
  static const level = IconData(0xEA01, fontFamily: 'ToolIcons');
  static const magnet = IconData(0xEA02, fontFamily: 'ToolIcons');
  static const tuningFork = IconData(0xEA03, fontFamily: 'ToolIcons');
}

/// [accent] is for icons, lines and words on dark, [fill] carries white.
enum Tool {
  level(
    'Spirit level',
    ToolIcons.level,
    '/spirit-level',
    Color(0xFF57E3DF),
    Color(0xFF00757A),
  ),
  compass(
    'Compass',
    Icons.explore,
    '/compass',
    Color(0xFFFF736E),
    Color(0xFFA8212E),
  ),

  /// Its screens use the colour of the sign as accent.
  concert(
    'Concert mode',
    Icons.music_note,
    '/concert-mode',
    AppColors.text,
    AppColors.stage,
  ),
  magnetic(
    'Magnetic field',
    ToolIcons.magnet,
    '/metal-detector',
    Color(0xFFB381F5),
    Color(0xFF6B30AF),
  ),
  microphone(
    'Microphone level',
    Icons.mic,
    '/decibel-meter',
    Color(0xFFFE8DC5),
    Color(0xFFC2337C),
  ),
  altitude(
    'Altitude calculator',
    Icons.terrain,
    '/altitude-calculator',
    Color(0xFF7ABEFD),
    Color(0xFF226FC3),
  ),
  vibration(
    'Vibration analyzer',
    Icons.vibration,
    '/vibration-analyzer',
    Color(0xFFFE973B),
    Color(0xFFB0540E),
  ),
  acceleration(
    'Acceleration meter',
    Icons.speed,
    '/g-force-meter',
    Color(0xFFBFF457),
    Color(0xFF426E1E),
  ),
  location(
    'My location',
    Icons.location_on,
    '/my-location',
    Color(0xFFF0A0FF),
    Color(0xFF9D2BB0),
  ),
  tuner(
    'Tuner',
    ToolIcons.tuningFork,
    '/tuner',
    Color(0xFF95A3FF),
    Color(0xFF26378F),
  ),
  check(
    'Sensor check',
    Icons.fact_check,
    '/sensor-check',
    AppColors.text,
    AppColors.surface,
  );

  const Tool(this.label, this.icon, this.route, this.accent, this.fill);

  final String label, route;
  final IconData icon;
  final Color accent, fill;

  /// Compass is red, and a red main action reads as delete.
  Color get active => this == compass ? AppColors.text : accent;

  /// Darker, so white on it stays readable. Only black has nothing darker.
  Color get pressedFill =>
      this == concert ? AppColors.surface : _mix(AppColors.stage, .16, fill);

  InstrumentColors get tileColors => InstrumentColors.onFillOf(accent, fill);

  /// Concert mode stays dark for its stage, Sensor check for the colours of the
  /// tools in its list.
  Ground get ground =>
      this == concert || this == check ? Ground.dark : Ground.of(fill);

  InstrumentColors get panelColors => InstrumentColors.onGround(accent, ground);
}

Color pressedAccent(Color accent) => _mix(AppColors.text, .25, accent);

abstract final class LampColors {
  static Color pressed(Color lamp) => _mix(lamp, .8, AppColors.stage);
  static Color ring(Color lamp) => _mix(lamp, .65, AppColors.surface);
  static Color ground(Color lamp) => _mix(lamp, .08, AppColors.lightOff);

  /// A very dark own colour still needs an icon you can see.
  static Color icon(Color lamp) => _mix(
    lamp.computeLuminance() < .1 ? AppColors.textMuted : lamp,
    .8,
    AppColors.surface,
  );
}

/// Made once: a slider in Concert mode builds the theme again on each step.
final _scheme =
    ColorScheme.fromSeed(
      seedColor: AppColors.light,
      brightness: Brightness.dark,
    ).copyWith(
      onPrimary: AppColors.onActive,
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surface,
      surfaceContainerHighest: AppColors.surface,
      outline: AppColors.control,
      outlineVariant: AppColors.line,
      error: AppColors.bad,
      scrim: AppColors.scrim,
    );

ThemeData appTheme([
  Color accent = AppColors.light,
  Ground ground = Ground.dark,
]) {
  final scheme = _scheme.copyWith(primary: accent);
  // The dialog and snack bar styles replace those of Material, font included.
  final font = Typography.material2021(
    platform: defaultTargetPlatform,
  ).white.bodyMedium!;
  return ThemeData(
    colorScheme: scheme,
    extensions: [ground],
    scaffoldBackgroundColor: ground.page,
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: AppColors.background,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    splashFactory: NoSplash.splashFactory,
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      barrierColor: AppColors.scrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
      ),
      titleTextStyle: font
          .merge(AppText.value)
          .copyWith(fontWeight: FontWeight.w500),
      contentTextStyle: font.merge(AppText.body),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.raised,
      contentTextStyle: font.merge(AppText.body),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const ToolTransitions(),
      },
    ),
  );
}
