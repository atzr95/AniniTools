import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'app_theme.dart';

/// The tapped tile and its parts that travel to the screen, in global
/// coordinates.
class TilePlace {
  const TilePlace(this.tile, {this.name, this.value, this.picture});

  final Rect tile;
  final Rect? name, value, picture;
}

/// Without it, as in a test or with less motion, the parts stand still.
class Opening extends InheritedWidget {
  const Opening({
    super.key,
    required this.animation,
    required this.place,
    required super.child,
  });

  /// 0 is the tile, 1 the screen.
  final Animation<double> animation;
  final TilePlace place;

  static Opening? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Opening>();

  @override
  bool updateShouldNotify(Opening old) =>
      old.animation != animation || old.place != place;
}

/// Moves [child] from its place on the tile to its own place on the screen.
class Travel extends StatelessWidget {
  const Travel({super.key, required this.from, required this.child});

  final Rect? Function(TilePlace place) from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opening = Opening.of(context);
    return _Travel(
      animation: opening?.animation,
      from: opening == null ? null : from(opening.place),
      child: child,
    );
  }
}

class _Travel extends SingleChildRenderObjectWidget {
  const _Travel({required this.animation, required this.from, super.child});

  final Animation<double>? animation;
  final Rect? from;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTravel(animation, from);

  @override
  void updateRenderObject(BuildContext context, _RenderTravel object) => object
    ..animation = animation
    ..from = from;
}

class _RenderTravel extends RenderProxyBox {
  _RenderTravel(this._animation, this._from);

  Animation<double>? _animation;
  set animation(Animation<double>? value) {
    if (value == _animation) return;
    if (attached) _animation?.removeListener(markNeedsPaint);
    _animation = value;
    if (attached) _animation?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Rect? _from;
  set from(Rect? value) {
    if (value == _from) return;
    _from = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final t = _animation?.value ?? 1, from = _from;
    if (t >= 1 || from == null || size.isEmpty) {
      return super.paint(context, offset);
    }
    // Hit tests and semantics keep the final place: the way there takes less
    // than half a second.
    final own = localToGlobal(Offset.zero);
    final small = applyBoxFit(BoxFit.contain, size, from.size).destination;
    final scale = small.width / size.width;
    final start = Alignment.centerLeft.inscribe(small, from).topLeft;
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.identity()
        ..translateByDouble(
          (start.dx - own.dx) * (1 - t),
          (start.dy - own.dy) * (1 - t),
          0,
          1,
        )
        ..scaleByDouble(scale + (1 - scale) * t, scale + (1 - scale) * t, 1, 1),
      super.paint,
    );
  }
}

/// Brings [child] in after the parts that travel, later for each [step].
class Rise extends StatelessWidget {
  const Rise({super.key, this.step = 0, required this.child});

  final int step;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = Opening.of(context)?.animation;
    if (animation == null) return child;
    final from = .35 + step * .1;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = ((animation.value - from) / (1 - from)).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, AppSpace.item * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
