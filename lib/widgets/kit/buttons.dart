import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'pressable.dart';

/// Main: at most one on a screen. Plain: Cancel and Done in a sheet. Quiet:
/// Reset.
enum AppButtonKind { main, plain, quiet }

/// When [onPressed] is null, give the reason in [ButtonRow.why] or in a line
/// over it.
class AppButton extends StatelessWidget {
  const AppButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = AppButtonKind.main,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final page = Ground.around(context);
    final on = onPressed != null;
    final (ground, pressed, ink) = switch (kind) {
      AppButtonKind.main => (accent, pressedAccent(accent), AppColors.onActive),
      AppButtonKind.plain => (
        AppColors.raised,
        AppColors.raisedPressed,
        AppColors.text,
      ),
      AppButtonKind.quiet => (page.surface, page.raised, AppColors.text),
    };
    final strong = on && kind != AppButtonKind.quiet;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: on,
        child: Pressable(
          onTap: onPressed,
          autofocus: autofocus,
          ground: on ? ground : Colors.transparent,
          pressed: pressed,
          border: on ? null : Border.all(color: page.raised),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSize.button,
              minWidth: double.infinity,
            ),
            child: Center(
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.tile,
                  vertical: AppSpace.tight,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: (strong ? AppText.bodyStrong : AppText.body).copyWith(
                    color: on ? ink : page.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Put the main button last: it is then near the thumb, and on top when large
/// text stacks them. [why] says why one is not available.
class ButtonRow extends StatelessWidget {
  const ButtonRow(this.buttons, {super.key, this.why});

  final List<Widget> buttons;
  final String? why;

  @override
  Widget build(BuildContext context) {
    final large = hasLargeText(context);
    final row = large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, button) in buttons.reversed.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpace.group),
                button,
              ],
            ],
          )
        : Row(
            children: [
              for (final (i, button) in buttons.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.group),
                Expanded(key: button.key, child: button),
              ],
            ],
          );
    if (why == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          why!,
          style: AppText.label.copyWith(color: Ground.around(context).muted),
          textAlign: TextAlign.end,
        ),
        const SizedBox(height: AppSpace.tight),
        row,
      ],
    );
  }
}

/// Shows [doneLabel] when [onPressed] returns true, so show no message as well.
class ConfirmButton extends StatefulWidget {
  const ConfirmButton(
    this.label, {
    super.key,
    this.doneLabel = 'Calibrated',
    required this.onPressed,
    this.onDone,
  });

  final String label, doneLabel;
  final FutureOr<bool> Function()? onPressed;
  final VoidCallback? onDone;

  @override
  State<ConfirmButton> createState() => _ConfirmButtonState();
}

class _ConfirmButtonState extends State<ConfirmButton> {
  Timer? _timer;

  Future<void> _press() async {
    if (!await widget.onPressed!() || !mounted) return;
    _timer?.cancel();
    setState(() {
      _timer = Timer(const Duration(milliseconds: 1400), () {
        setState(() => _timer = null);
        widget.onDone?.call();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: _timer != null,
    child: AppButton(
      _timer == null ? widget.label : widget.doneLabel,
      onPressed: widget.onPressed == null ? null : _press,
    ),
  );
}

class QuietLink extends StatelessWidget {
  const QuietLink(
    this.label, {
    super.key,
    required this.onPressed,
    this.semanticLabel,
  });

  final String label;
  final String? semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Pressable(
        onTap: onPressed,
        radius: AppSpace.tile,
        bleed: AppSpace.tight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSize.touch,
            minWidth: AppSize.touch,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              semanticsLabel: semanticLabel,
              textAlign: TextAlign.center,
              style: AppText.body,
            ),
          ),
        ),
      ),
    ),
  );
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.text,
    this.ground = Colors.transparent,
    this.size = AppSize.touch,
    this.selected,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color, ground;
  final double size;

  /// Null for a button that has no on and off.
  final bool? selected;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    // VoiceOver does not read a tooltip.
    excludeFromSemantics: true,
    child: MergeSemantics(
      child: Semantics(
        button: true,
        label: label,
        toggled: selected,
        enabled: onPressed != null,
        child: Pressable(
          onTap: onPressed,
          ground: ground,
          radius: size / 2,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, size: AppSize.icon, color: color),
          ),
        ),
      ),
    ),
  );
}
