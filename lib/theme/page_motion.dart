import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'opening.dart';

/// A tool grows out of the [TilePlace] in the route argument, see openTool().
class ToolTransitions extends PageTransitionsBuilder {
  const ToolTransitions();

  @override
  Duration get transitionDuration => AppMotion.open;

  @override
  Duration get reverseTransitionDuration => AppMotion.close;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final onIos = Theme.of(context).platform == TargetPlatform.iOS;
    final swiping = onIos && route.popGestureInProgress;
    // Cupertino brings the back swipe. Its slide runs only under the finger.
    final page = onIos
        ? CupertinoRouteTransitionMixin.buildPageTransitions<T>(
            route,
            context,
            swiping ? animation : kAlwaysCompleteAnimation,
            kAlwaysDismissedAnimation,
            child,
          )
        : child;
    final place = route.settings.arguments;
    final motion = swiping ? kAlwaysCompleteAnimation : animation;
    if (place is! TilePlace || AppMotion.less(context)) {
      return FadeTransition(opacity: motion, child: page);
    }
    return _Grow(animation: motion, place: place, child: page);
  }
}

class _Grow extends StatefulWidget {
  const _Grow({
    required this.animation,
    required this.place,
    required this.child,
  });

  final Animation<double> animation;
  final TilePlace place;
  final Widget child;

  @override
  State<_Grow> createState() => _GrowState();
}

class _GrowState extends State<_Grow> {
  late CurvedAnimation _size, _fade;

  void _start() {
    _size = CurvedAnimation(
      parent: widget.animation,
      curve: AppMotion.grow,
      reverseCurve: AppMotion.grow.flipped,
    );
    _fade = CurvedAnimation(
      parent: widget.animation,
      curve: const Threshold(0),
      // On the way back the last part shows the tile again.
      reverseCurve: const Interval(0, .35),
    );
  }

  void _stop() {
    _size.dispose();
    _fade.dispose();
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_Grow old) {
    super.didUpdateWidget(old);
    if (old.animation == widget.animation) return;
    _stop();
    _start();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: ClipRRect(
      clipper: _GrowClipper(_size, widget.place.tile),
      child: Opening(
        animation: _size,
        place: widget.place,
        child: widget.child,
      ),
    ),
  );
}

class _GrowClipper extends CustomClipper<RRect> {
  _GrowClipper(this.animation, this.from) : super(reclip: animation);

  final Animation<double> animation;
  final Rect from;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    Rect.lerp(from, Offset.zero & size, animation.value)!,
    Radius.circular(AppRadius.tile * (1 - animation.value)),
  );

  @override
  bool shouldReclip(_GrowClipper old) =>
      old.animation != animation || old.from != from;
}
