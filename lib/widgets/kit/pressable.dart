import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// It has no role for a screen reader: the part that uses it adds Semantics.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.ground = Colors.transparent,
    this.pressed,
    this.radius = AppRadius.tile,
    this.bleed = 0,
    this.border,
    this.autofocus = false,
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color ground;

  /// The raised colour of the page when null.
  final Color? pressed;
  final double radius;

  /// How far the ground passes [child] left and right. Rows use 12.
  final double bleed;
  final BoxBorder? border;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final round = BorderRadius.circular(widget.radius);
    void down(bool value) {
      if (mounted && value != _down) setState(() => _down = value);
    }

    return FocusableActionDetector(
      enabled: onTap != null,
      autofocus: widget.autofocus,
      mouseCursor: onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => onTap?.call(),
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onTapDown: onTap == null ? null : (_) => down(true),
        onTapUp: onTap == null ? null : (_) => down(false),
        onTapCancel: onTap == null ? null : () => down(false),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              left: -widget.bleed,
              right: -widget.bleed,
              child: AnimatedContainer(
                duration: AppMotion.press,
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: _down
                      ? widget.pressed ?? Ground.around(context).raised
                      : widget.ground,
                  border: widget.border,
                  borderRadius: round,
                ),
              ),
            ),
            ClipRRect(
              borderRadius: widget.bleed == 0 ? round : BorderRadius.zero,
              clipBehavior: widget.bleed == 0 ? Clip.antiAlias : Clip.none,
              child: widget.child,
            ),
            if (_focused)
              Positioned.fill(
                left: -widget.bleed - 4,
                right: -widget.bleed - 4,
                top: -4,
                bottom: -4,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.text, width: 2),
                      borderRadius: BorderRadius.circular(widget.radius + 4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
