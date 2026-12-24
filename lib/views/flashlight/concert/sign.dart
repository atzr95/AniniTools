import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/text_style_config.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/text_styles/led_matrix_renderer.dart';
import '../../../widgets/text_styles/neon_glow_renderer.dart';
import '../../../widgets/text_styles/pixel_retro_renderer.dart';
import '../../../widgets/text_styles/seven_segment_renderer.dart';
import '../../../widgets/text_styles/stadium_bulb_renderer.dart';
import 'concert_settings.dart';

/// The [preview] makes a long message smaller; the show lets it scroll past.
/// Does not listen to [settings]: build it again after a change.
class Sign extends StatefulWidget {
  const Sign(
    this.settings, {
    super.key,
    required this.scrolls,
    this.preview = false,
  });

  final ConcertSettings settings;
  final bool scrolls, preview;

  @override
  State<Sign> createState() => _SignState();
}

class _SignState extends State<Sign> with SingleTickerProviderStateMixin {
  /// Half is the middle, so a scroll starts from where the sign stands.
  late final _clock = AnimationController(vsync: this, value: .5);
  final _picture = SnapshotController(allowSnapshotting: true);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(Sign old) {
    super.didUpdateWidget(old);
    if (widget.scrolls && !old.scrolls) _clock.value = .5;
    _picture.clear();
    _run();
  }

  bool get _across =>
      widget.settings.scrollDirection == ScrollDirection.horizontal;

  /// How far a scroll goes to each side, in stages: one, or more until the end
  /// of a long text has been on screen too.
  double _travel = 1;

  void _setTravel(double stage) {
    final colors = widget.settings.colors();
    final text = !widget.scrolls || !_across
        ? 0.0
        : switch (widget.settings.textStyle) {
            TextDisplayStyle.ledMatrix => _led(colors).leastWidth,
            TextDisplayStyle.pixel => _pixel(colors).leastWidth,
            TextDisplayStyle.stadium => _bulb(colors).leastWidth,
            _ => 0.0,
          };
    final travel = math.max(1.0, (1 + text / stage) / 2);
    if (travel == _travel) return;
    _travel = travel;
    // The clock cannot change while the sign is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _run();
    });
  }

  void _run() {
    final settings = widget.settings;
    if (!widget.scrolls && settings.colorMode != ColorMode.rainbow) {
      return _clock.stop();
    }
    // A longer way takes longer, so the text is as easy to read.
    final time = Duration(
      milliseconds: (10000 / settings.scrollSpeed * _travel).round(),
    );
    if (_clock.isAnimating && _clock.duration == time) return;
    _clock
      ..duration = time
      ..repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    _picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    return Semantics(
      image: true,
      label: settings.message,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, stage) {
          _setTravel(stage.maxWidth);
          return settings.colorMode == ColorMode.rainbow
              ? AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) => _stage(context, _clock.value),
                )
              : _stage(context, 0);
        },
      ),
    );
  }

  Widget _stage(BuildContext context, double turn) {
    final settings = widget.settings;
    final sign = Center(child: _sign(context, settings.colors(turn)));
    return ColoredBox(
      color: settings.background(turn),
      child: CustomPaint(
        foregroundPainter: settings.textStyle == TextDisplayStyle.pixel
            ? PixelScreenPainter(settings.pixel)
            : null,
        child: ClipRect(
          child: !widget.scrolls
              ? sign
              : SlideTransition(
                  position: _clock.drive(
                    _across
                        ? Tween(
                            begin: Offset(_travel, 0),
                            end: Offset(-_travel, 0),
                          )
                        : Tween(
                            begin: const Offset(0, 1),
                            end: const Offset(0, -1),
                          ),
                  ),
                  // The move does not draw all dots again.
                  child: RepaintBoundary(child: sign),
                ),
        ),
      ),
    );
  }

  /// A long text gets smaller in the preview and where it scrolls up, as only a
  /// scroll to the side brings its ends on screen. There it stays large enough
  /// for a crowd.
  double _minScale(double show, double preview) => widget.preview
      ? preview
      : widget.scrolls && !_across
      ? 0
      : show;

  /// The short side of the screen, in phones.
  double get _screens => MediaQuery.sizeOf(context).shortestSide / 390;

  static List<Color>? _gradient(List<Color> colors) =>
      colors.length > 1 ? colors : null;

  LEDMatrixPainter _led(List<Color> colors) => LEDMatrixPainter(
    text: widget.settings.shownMessage,
    primaryColor: colors.first,
    gradientColors: _gradient(colors),
    config: widget.settings.led,
    minScale: _minScale(math.min(1.5 * _screens, 3), .2),
    scrolls: !widget.scrolls
        ? null
        : _across
        ? Axis.horizontal
        : Axis.vertical,
  );

  PixelRetroPainter _pixel(List<Color> colors) => PixelRetroPainter(
    text: widget.settings.shownMessage,
    primaryColor: colors.first,
    gradientColors: _gradient(colors),
    config: widget.settings.pixel,
    minScale: _minScale(math.min(3 * _screens, 4), .2),
  );

  StadiumBulbPainter _bulb(List<Color> colors) => StadiumBulbPainter(
    text: widget.settings.shownMessage,
    primaryColor: colors.first,
    gradientColors: _gradient(colors),
    config: widget.settings.stadium,
    minScale: _minScale(.2, .05),
  );

  Widget _sign(BuildContext context, List<Color> colors) {
    final settings = widget.settings;
    final text = settings.shownMessage;
    final first = colors.first;
    final gradient = _gradient(colors);
    Widget paint(CustomPainter painter) =>
        CustomPaint(size: Size.infinite, painter: painter);

    return switch (settings.textStyle) {
      TextDisplayStyle.ledMatrix => paint(_led(colors)),
      TextDisplayStyle.sevenSegment => paint(
        SevenSegmentPainter(
          text: text,
          primaryColor: first,
          gradientColors: gradient,
          config: settings.sevenSegment,
        ),
      ),
      TextDisplayStyle.pixel => paint(_pixel(colors)),
      TextDisplayStyle.stadium => _bulbs(_bulb(colors)),
      TextDisplayStyle.neon => _fit(
        context,
        (size, _) => NeonGlowText(
          text: text,
          primaryColor: first,
          glowColor: settings.neon.glowColor ?? first,
          gradientColors: gradient,
          fontSize: size,
          intensity: settings.neon.intensity.multiplier,
          flickerMode: settings.neon.flickerMode,
          pulseGlow: settings.neon.pulseGlow,
        ),
      ),
      TextDisplayStyle.normal => _fit(
        context,
        (size, width) => _effect(
          // The gradient starts at the corner of the layer, so of the text.
          RepaintBoundary(
            child: Text(
              text,
              style: TextStyle(
                fontSize: size,
                fontWeight: settings.fontWeight,
                color: gradient == null ? first : null,
                foreground: gradient == null
                    ? null
                    : (Paint()
                        ..shader = LinearGradient(
                          colors: gradient,
                        ).createShader(Rect.fromLTWH(0, 0, width, size))),
              ),
              textAlign: TextAlign.center,
              textWidthBasis: TextWidthBasis.longestLine,
            ),
          ),
        ),
      ),
    };
  }

  /// Bulbs are slow to draw, so they become pictures. A frame only moves them
  /// and gives the light of a rainbow its colours.
  Widget _bulbs(StadiumBulbPainter painter) {
    Widget draw(CustomPainter painter) =>
        CustomPaint(size: Size.infinite, painter: painter);
    return LayoutBuilder(
      builder: (context, stage) {
        final width = math.max(stage.maxWidth, painter.leastWidth);
        final glow = painter.glowIn(Size(width, stage.maxHeight));
        final size = Size(width + 2 * glow, stage.maxHeight + 2 * glow);
        // The largest picture that every phone can hold.
        if (size.longestSide * MediaQuery.devicePixelRatioOf(context) > 4096) {
          return draw(painter);
        }
        Widget picture(CustomPainter painter) => SnapshotWidget(
          controller: _picture,
          autoresize: true,
          child: Padding(padding: EdgeInsets.all(glow), child: draw(painter)),
        );
        return OverflowBox(
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: widget.settings.colorMode != ColorMode.rainbow
              ? picture(painter)
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    picture(painter.only(BulbLayer.socket)),
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) =>
                          painter.lightIn(bounds.deflate(glow)),
                      child: picture(painter.only(BulbLayer.light)),
                    ),
                    picture(painter.only(BulbLayer.shine)),
                  ],
                ),
        );
      },
    );
  }

  /// Text for a crowd: size 72 is more than a third of the short side of the
  /// screen.
  Widget _fit(
    BuildContext context,
    Widget Function(double size, double width) text,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final upright = widget.settings.orientation == ScreenOrientation.portrait;
    final stage = upright ? screen.shortestSide : screen.longestSide;
    final high =
        (upright ? screen.longestSide : screen.shortestSide) -
        2 * AppSpace.item;
    Size measure(String text, double size, [double width = double.infinity]) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.copyWith(
            fontSize: size,
            letterSpacing: 2,
            fontWeight: widget.settings.fontWeight,
          ),
        ),
        textDirection: TextDirection.ltr,
        textWidthBasis: TextWidthBasis.longestLine,
      )..layout(maxWidth: width);
      final measured = painter.size;
      painter.dispose();
      return measured;
    }

    final message = widget.settings.message;
    // A word is never broken: the longest one sets the largest size.
    final words = measure(message.replaceAll(RegExp(r'\s+'), '\n'), 100).width;
    var size = math.min(
      widget.settings.fontSize * screen.shortestSide / 200,
      stage / math.max(words, 1) * 95,
    );
    // Many lines get smaller until all of them fit, and then use the width.
    var box = measure(message, size, stage);
    while (size > 12 && box.height > high) {
      size *= .9;
      box = measure(message, size, stage);
    }
    return Padding(
      padding: widget.preview
          ? const EdgeInsets.symmetric(
              horizontal: AppSpace.item,
              vertical: AppSpace.tight,
            )
          : const EdgeInsets.all(AppSpace.item),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        // As wide as the show, so the preview is the show made smaller.
        child: SizedBox(
          width: stage,
          child: Center(
            // Its size is a setting; the phone's text size would break words.
            child: MediaQuery.withNoTextScaling(child: text(size, box.width)),
          ),
        ),
      ),
    );
  }

  Widget _effect(Widget child) => switch (widget.settings.effectMode) {
    EffectMode.none => child,
    EffectMode.pulse => _PulseEffect(child: child),
    EffectMode.sparkle => _SparkleEffect(child: child),
  };
}

class _PulseEffect extends StatefulWidget {
  const _PulseEffect({required this.child});

  final Widget child;

  @override
  State<_PulseEffect> createState() => _PulseEffectState();
}

class _PulseEffectState extends State<_PulseEffect>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    duration: const Duration(seconds: 1),
    vsync: this,
  )..repeat(reverse: true);
  late final _scale = Tween<double>(
    begin: .9,
    end: 1.1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

class _SparkleEffect extends StatefulWidget {
  const _SparkleEffect({required this.child});

  final Widget child;

  @override
  State<_SparkleEffect> createState() => _SparkleEffectState();
}

class _SparkleEffectState extends State<_SparkleEffect>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    duration: const Duration(seconds: 2),
    vsync: this,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: [
          for (final move in const [-.3, .0, .3])
            (_controller.value + move).clamp(0.0, 1.0),
        ],
        colors: const [Colors.transparent, Colors.white, Colors.transparent],
      ).createShader(bounds),
      child: child,
    ),
    child: widget.child,
  );
}
