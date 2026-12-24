import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/compass_viewmodel.dart';
import '../../widgets/kit/kit.dart';

class GlanceTiles extends StatelessWidget {
  const GlanceTiles({super.key, required this.model});

  final CompassViewModel model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final tiles = [
        if (!model.isTiltMissing) _level(context),
        if (!model.isHeadingMissing) _compass(context),
      ];
      if (tiles.isEmpty) return const SizedBox.shrink();
      final gap = AppLayout.of(context).short ? AppSpace.tight : AppSpace.tile;
      if (hasLargeText(context)) {
        return Column(
          children: [
            for (final tile in tiles) ...[tile, SizedBox(height: gap)],
          ],
        );
      }
      return Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, tile) in tiles.indexed) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(child: tile),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _level(BuildContext context) {
    final pitch = model.pitch * 180 / math.pi;
    final roll = model.roll * 180 / math.pi;
    final tilt = tiltOf(pitch, roll);
    final level = model.hasTilt && tilt < levelTolerance;
    return _tile(
      context,
      Tool.level,
      value: model.hasTilt ? '${formatNumber(tilt)}°' : null,
      word: level
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check,
                  size: AppSpace.item,
                  color: AppColors.goodOnFill,
                ),
                const SizedBox(width: AppSpace.hair),
                Text(
                  'Level',
                  style: AppText.label.copyWith(color: AppColors.goodOnFill),
                ),
              ],
            )
          : const TileLabel('Not level'),
      painter: _LevelPainter(model.hasTilt ? Offset(pitch, roll) : null),
    );
  }

  Widget _compass(BuildContext context) => _tile(
    context,
    Tool.compass,
    value: model.hasHeading ? '${model.heading.round() % 360}°' : null,
    word: TileLabel(model.getFullDirectionName()),
    painter: _CompassPainter(model.hasHeading ? model.heading : null),
  );

  Widget _tile(
    BuildContext context,
    Tool tool, {
    required String? value,
    required Widget word,
    required CustomPainter painter,
  }) {
    final layout = AppLayout.of(context);
    final inset = layout.short ? AppSpace.tight : AppSpace.tile;
    return ToolTile(
      tool,
      minHeight: hasLargeText(context) ? 0 : layout.glance,
      childrenAtBottom: !layout.wide,
      picture: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, 0, AppSpace.tile, inset),
          child: CustomPaint(painter: painter, size: Size.square(layout.dial)),
        ),
      ),
      children: value == null
          ? const [TileStatus.updating()]
          : [
              TileValue(value),
              SizedBox(height: layout.short ? 0 : AppSpace.hair),
              word,
            ],
    );
  }
}

class _LevelPainter extends CustomPainter {
  _LevelPainter(this.tilt);

  /// Pitch and roll in degrees.
  final Offset? tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.level.tileColors;
    final radius = size.shortestSide / 2 - 1;
    final tilt = this.tilt;
    final level = tilt != null && tilt.distance < levelTolerance;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..drawCircle(Offset.zero, radius, strokePaint(colors.tick, 1.5))
      ..drawCircle(
        Offset.zero,
        radius * .36,
        strokePaint(level ? colors.good : colors.tick, 1.5),
      );
    if (tilt == null) return;
    canvas.drawCircle(
      bubbleOffset(tilt.dx, tilt.dy, each: radius * .1, limit: radius * .68),
      radius * .27,
      Paint()..color = level ? colors.good : colors.ink,
    );
  }

  @override
  bool shouldRepaint(_LevelPainter old) => old.tilt != tilt;
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.heading);

  final double? heading;

  @override
  void paint(Canvas canvas, Size size) {
    final heading = this.heading;
    final colors = Tool.compass.tileColors;
    final radius = size.shortestSide / 2 - 1;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-(heading ?? 0) * math.pi / 180);
    final step = radius > 50 ? 15 : 30;
    for (var angle = 0; angle < 360; angle += step) {
      final way = Offset.fromDirection(angle * math.pi / 180);
      canvas.drawLine(
        way * radius,
        way * (radius - (angle % 90 == 0 ? 7 : 4)),
        strokePaint(colors.tick, 1.5),
      );
    }
    if (heading == null) return;
    final point = radius * .72, side = radius * .2;
    for (final (tip, color) in [(-point, colors.ink), (point, colors.ghost)]) {
      canvas.drawPath(
        Path()
          ..moveTo(-side, 0)
          ..lineTo(0, tip)
          ..lineTo(side, 0)
          ..close(),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.heading != heading;
}
