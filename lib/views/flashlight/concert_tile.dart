import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../../widgets/kit/kit.dart';
import '../../widgets/text_styles/gradient_color.dart';

class ConcertTile extends StatefulWidget {
  const ConcertTile({super.key, required this.active});

  final bool active;

  @override
  State<ConcertTile> createState() => _ConcertTileState();
}

class _ConcertTileState extends State<ConcertTile> {
  String _text = '';
  List<Color> _colors = const [AppColors.text];

  /// One colour per lamp, null where it is dark. Rows of [_width].
  List<Color?> _lamps = const [];
  int _width = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ConcertTile old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    var text = 'I ❤️ MUSIC';
    var colors = const [Colors.white];
    try {
      final prefs = await SharedPreferences.getInstance();
      text = prefs.getString('concert_message') ?? text;
      colors = switch (prefs.getInt('concert_color_mode')) {
        // The index of ColorMode: 1 is gradient, 2 is rainbow.
        1 => [
          for (final value in jsonDecode(
            prefs.getString('concert_gradient_colors') ?? '[]',
          ))
            Color(value as int),
        ],
        2 => [
          for (var hue = 0.0; hue < 360; hue += 60)
            HSVColor.fromAHSV(1, hue, .7, 1).toColor(),
        ],
        _ => [Color(prefs.getInt('concert_solid_color') ?? 0xFFFFFFFF)],
      };
    } catch (e) {
      debugPrint('Failed to load the concert sign: $e');
    }
    if (colors.isEmpty) colors = const [Colors.white];
    if (!mounted) return;
    setState(() {
      _text = text;
      _colors = colors;
    });
    final font = DefaultTextStyle.of(context).style;
    final (lamps, width) = await _sample(text, font);
    if (mounted && text == _text) {
      setState(() {
        _lamps = lamps;
        _width = width;
      });
    }
  }

  static const _rows = 14;

  /// One lamp for each pixel. An emoji keeps its own colours; letters come back
  /// white and take the sign colour.
  static Future<(List<Color?>, int)> _sample(
    String text,
    TextStyle font,
  ) async {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: font.copyWith(
          fontSize: 11,
          height: 1,
          letterSpacing: 0,
          fontWeight: FontWeight.w700,
          color: AppColors.onFill,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = math.max(painter.width.ceil(), 1);
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), Offset(0, (_rows - painter.height) / 2));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, _rows);
    final bytes = await image.toByteData() ?? ByteData(width * _rows * 4);
    image.dispose();
    picture.dispose();
    return (
      [
        for (var at = 0; at < width * _rows * 4; at += 4)
          if (bytes.getUint8(at + 3) > 110)
            Color.fromARGB(
              255,
              bytes.getUint8(at),
              bytes.getUint8(at + 1),
              bytes.getUint8(at + 2),
            )
          else
            null,
      ],
      width,
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = _colors.first;
    final name = ToolName(
      Tool.concert,
      color: color.computeLuminance() < .05 ? AppColors.text : color,
    );
    return ToolTileFrame(
      tool: Tool.concert,
      minHeight: AppLayout.of(context).slim,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.tile),
        child: Row(
          children: [
            // The sign is only decoration once the name needs the whole line.
            if (hasLargeText(context))
              Expanded(child: name)
            else ...[
              name,
              const SizedBox(width: AppSpace.item),
              Expanded(
                child: ExcludeSemantics(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: CustomPaint(
                      size: const Size(176, 32),
                      painter: _SignPainter(_lamps, _width, _colors),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SignPainter extends CustomPainter {
  _SignPainter(this.lamps, this.width, this.colors);

  final List<Color?> lamps;
  final int width;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (lamps.isEmpty) return;
    // A long message is cut at the right: smaller lamps could not be read.
    final lamp = math.max(
      math.min(size.width / width, size.height / _ConcertTileState._rows),
      1.6,
    );
    final left = math.max(size.width - width * lamp, 0.0);
    final top = (size.height - _ConcertTileState._rows * lamp) / 2;
    canvas.clipRect(Offset.zero & size);
    for (final (i, own) in lamps.indexed) {
      if (own == null) continue;
      final column = i % width;
      final paint = Paint()
        ..color = HSVColor.fromColor(own).saturation > .2
            ? own
            : getGradientColor(column / width, colors);
      canvas.drawCircle(
        Offset(left + (column + .5) * lamp, top + (i ~/ width + .5) * lamp),
        lamp * .4,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.lamps != lamps || old.colors != colors;
}
