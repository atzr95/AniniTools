import 'package:flutter/material.dart';

import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../views/flashlight/light_options.dart';

/// The rays are drawn past the box of [size].
class LightIcon extends StatefulWidget {
  const LightIcon(
    this.mode, {
    super.key,
    required this.on,
    required this.size,
    required this.color,
    this.outline = false,
  });

  final LightMode mode;
  final bool on;
  final double size;
  final Color color;
  final bool outline;

  @override
  State<LightIcon> createState() => _LightIconState();
}

class _LightIconState extends State<LightIcon> with TickerProviderStateMixin {
  late final _flip = AnimationController(
    vsync: this,
    duration: _flipTime,
    value: 1,
  );
  late final _beat = AnimationController(vsync: this);

  /// The strobe icon stays far below three flashes a second, for safe eyes.
  void _setBeat() {
    final time = !widget.on || AppMotion.less(context)
        ? null
        : switch (widget.mode) {
            LightMode.strobe => const Duration(milliseconds: 700),
            LightMode.sos => const Duration(milliseconds: 3600),
            _ => null,
          };
    if (time == _beat.duration) return;
    _beat
      ..duration = time
      ..value = 0;
    if (time != null) _beat.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setBeat();
  }

  @override
  void didUpdateWidget(LightIcon old) {
    super.didUpdateWidget(old);
    _setBeat();
    if (old.on != widget.on) {
      _flip.forward(from: AppMotion.less(context) ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _LightPainter(
        widget,
        face: lampColor(widget.mode),
        flip: _flip,
        beat: _beat.duration == null ? null : _beat,
      ),
    ),
  );
}

const _flipTime = Duration(milliseconds: 580);
const _out = Cubic(.2, .8, .2, 1);
const _shoot = Cubic(.2, .9, .25, 1.25);
const _slide = Interval(0, 200 / 580, curve: _out);
const _firstRay = Interval(100 / 580, 520 / 580, curve: _shoot);
const _otherRays = Interval(160 / 580, 1, curve: _shoot);

final _press = TweenSequence([
  TweenSequenceItem(
    tween: Tween(begin: .9, end: 1.04).chain(CurveTween(curve: _out)),
    weight: 180,
  ),
  TweenSequenceItem(
    tween: Tween(begin: 1.04, end: 1.0).chain(CurveTween(curve: _out)),
    weight: 120,
  ),
  TweenSequenceItem(tween: ConstantTween(1.0), weight: 280),
]);

// The shapes come from design/app/instruments.js.
const _box = 64.0;

const _torchRays = [
  (Offset(32, 11), Offset(32, 2)),
  (Offset(17, 12), Offset(11, 4)),
  (Offset(47, 12), Offset(53, 4)),
];
const _strobeRays = [
  (Offset(9, 20), Offset(2, 15)),
  (Offset(7, 33), Offset(-2, 33)),
  (Offset(9, 46), Offset(2, 51)),
  (Offset(55, 20), Offset(62, 15)),
  (Offset(57, 33), Offset(66, 33)),
  (Offset(55, 46), Offset(62, 51)),
];

final _glass = RRect.fromLTRBR(12, 17, 52, 24, const Radius.circular(2.5));
final _track = RRect.fromLTRBR(28.5, 41, 35.5, 57, const Radius.circular(3.5));

final _body = Path()
  ..moveTo(13, 28)
  ..lineTo(51, 28)
  ..relativeCubicTo(0, 8, -8, 9, -8, 17)
  ..lineTo(43, 59)
  ..arcToPoint(const Offset(39, 63), radius: const Radius.circular(4))
  ..lineTo(25, 63)
  ..arcToPoint(const Offset(21, 59), radius: const Radius.circular(4))
  ..lineTo(21, 45)
  ..relativeCubicTo(0, -8, -8, -9, -8, -17)
  ..close();

final _bolt = Path()
  ..addPolygon(const [
    Offset(37, 3),
    Offset(14, 36),
    Offset(28, 36),
    Offset(24, 61),
    Offset(49, 26),
    Offset(34, 26),
  ], true);

final _moon = Path()
  ..moveTo(40, 6)
  ..arcToPoint(
    const Offset(58, 46),
    radius: const Radius.circular(27),
    largeArc: true,
    clockwise: false,
  )
  ..arcToPoint(const Offset(40, 6), radius: const Radius.circular(24))
  ..close();

final _phone = RRect.fromLTRBR(15, 3, 49, 61, const Radius.circular(5));
const _face = Rect.fromLTRB(20, 11, 44, 51);

class _LightPainter extends CustomPainter {
  _LightPainter(this.icon, {required this.face, required this.flip, this.beat})
    : super(repaint: Listenable.merge([flip, beat]));

  final LightIcon icon;
  final Color face;
  final Animation<double> flip;

  /// Null while nothing flashes.
  final Animation<double>? beat;

  @override
  void paint(Canvas canvas, Size size) {
    final on = icon.on;
    // Too small for a switch.
    final small = size.width < 32;
    final press = _press.evaluate(flip);
    canvas
      ..save()
      ..scale(size.width / _box)
      // Without its rays the torch stands in the middle.
      ..translate(
        _box / 2,
        _box / 2 +
            (icon.mode == LightMode.normal && !on
                ? _box * (small ? -.12 : -.08)
                : 0),
      )
      ..scale(press)
      ..translate(-_box / 2, -_box / 2);
    switch (icon.mode) {
      case LightMode.normal:
        _torch(canvas, small);
      case LightMode.strobe:
        final beat = this.beat;
        final fill = _fill(beat != null && beat.value >= .5 ? .25 : 1);
        canvas.drawPath(_bolt, fill);
        if (on) _rays(canvas, _strobeRays, fill.color);
      case LightMode.sos:
        _morse(canvas);
      case LightMode.red:
        canvas.drawPath(_moon, _fill());
        if (on) {
          canvas
            ..drawCircle(const Offset(50, 14), 2.5, _fill())
            ..drawCircle(const Offset(58, 26), 2, _fill())
            ..drawCircle(const Offset(46, 28), 1.5, _fill());
        }
      case LightMode.screen:
        canvas.drawDRRect(_phone, RRect.fromRectXY(_face, 0, 0), _fill());
        if (on) canvas.drawRect(_face, Paint()..color = face);
    }
    canvas.restore();
  }

  Paint _fill([double opacity = 1]) =>
      Paint()..color = icon.color.withValues(alpha: opacity);

  void _torch(Canvas canvas, bool small) {
    final on = icon.on, outline = icon.outline && !on;
    canvas
      ..drawRRect(
        _glass,
        on ? (Paint()..color = Colors.white) : _fill(outline ? 1 : .4),
      )
      ..drawPath(
        _body,
        outline
            ? (_fill()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4.5)
            : _fill(),
      );
    if (!small) {
      final slid = _slide.transform(flip.value);
      canvas
        ..drawRRect(
          _track,
          Paint()..color = on ? AppColors.light : AppColors.lightOff,
        )
        ..drawCircle(
          Offset(32, 53.5 - 8 * (on ? slid : 1 - slid)),
          3.5,
          _fill(),
        );
    }
    if (on) _rays(canvas, _torchRays, icon.color);
  }

  /// Each ray grows from the bottom of its own box.
  void _rays(Canvas canvas, List<(Offset, Offset)> rays, Color color) {
    for (final (from, to) in rays) {
      final time = from == rays.first.$1 ? _firstRay : _otherRays;
      final out = time.transform(flip.value);
      final box = Rect.fromPoints(from, to);
      canvas
        ..save()
        ..translate(box.center.dx, box.bottom)
        ..scale(.2 + .8 * out)
        ..translate(-box.center.dx, 8 * (1 - out) - box.bottom)
        ..drawLine(
          from,
          to,
          Paint()
            ..color = color.withValues(alpha: color.a * out.clamp(0, 1))
            ..strokeWidth = 4.5
            ..strokeCap = StrokeCap.round,
        )
        ..restore();
    }
  }

  void _morse(Canvas canvas) {
    for (var i = 0; i < 9; i++) {
      final paint = _fill(_markOpacity(i));
      final column = i % 3;
      if (i ~/ 3 == 1) {
        canvas.drawRRect(
          RRect.fromRectXY(Rect.fromLTWH(6 + 18.0 * column, 28, 16, 8), 4, 4),
          paint,
        );
      } else {
        canvas.drawCircle(
          Offset(20 + 12.0 * column, i < 3 ? 10 : 54),
          4,
          paint,
        );
      }
    }
  }

  double _markOpacity(int mark) {
    final beat = this.beat;
    if (beat == null) return 1;
    final since = (beat.value - mark * .1) % 1;
    return 1 - .65 * Curves.ease.transform(((since - .09) / .05).clamp(0, 1));
  }

  @override
  bool shouldRepaint(_LightPainter old) => true;
}
