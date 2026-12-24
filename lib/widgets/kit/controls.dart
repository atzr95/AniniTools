import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'pressable.dart';

class Segment<T> {
  const Segment(this.value, this.label, {this.icon, this.semanticLabel});

  final T value;
  final String label;

  /// 24 by 24, in its own colour.
  final Widget? icon;
  final String? semanticLabel;
}

class SegmentedBar<T> extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.columns,
    this.ground,
  });

  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final int? columns;

  /// Use [AppColors.background] in a sheet.
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final page = Ground.around(context);
    final icons = segments.any((segment) => segment.icon != null);
    final large = hasLargeText(context);
    final perRow = !large
        ? columns ?? segments.length
        : icons
        ? segments.length.clamp(1, 3)
        : segments.length <= 2
        ? 1
        : 2;
    final down = (segments.length / perRow).ceil();
    final chosen = segments.indexWhere((segment) => segment.value == selected);
    double place(int at, int of) => of < 2 ? 0 : -1 + 2 * at / (of - 1);
    final less = AppMotion.less(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ground ?? page.surface,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              if (chosen >= 0)
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: less ? Duration.zero : AppMotion.small,
                    curve: AppMotion.curve,
                    alignment: Alignment(
                      place(chosen % perRow, perRow),
                      place(chosen ~/ perRow, down),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: 1 / perRow,
                      heightFactor: 1 / down,
                      child: _FadeIn(
                        key: less ? ValueKey(chosen) : null,
                        fade: less,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: page.raised,
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var start = 0; start < segments.length; start += perRow)
                    Row(
                      children: [
                        for (var i = start; i < start + perRow; i++)
                          Expanded(
                            child: i < segments.length
                                ? _segment(context, segments[i], icons)
                                : const SizedBox(),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, Segment<T> segment, bool icons) {
    final chosen = segment.value == selected;
    final page = Ground.around(context);
    final color = !chosen
        ? page.muted
        : page == Ground.dark
        ? AppColors.text
        : AppColors.onFill;
    return Semantics(
      label: segment.semanticLabel ?? segment.label,
      selected: chosen,
      button: true,
      excludeSemantics: true,
      onTap: () => onChanged(segment.value),
      child: Pressable(
        onTap: () => onChanged(segment.value),
        radius: AppRadius.control,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: icons ? AppLayout.of(context).slim : AppSize.touch,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: icons ? 2 : AppSpace.tight,
              vertical: AppSpace.hair,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: icons
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: AppSize.icon,
                          child: segment.icon,
                        ),
                        const SizedBox(height: AppSpace.hair),
                        Text(
                          segment.label,
                          style: AppText.label.copyWith(color: color),
                        ),
                      ],
                    )
                  : Text(
                      segment.label,
                      style: AppText.body.copyWith(color: color),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FadeIn extends StatelessWidget {
  const _FadeIn({super.key, required this.fade, required this.child});

  final bool fade;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: fade ? 0 : 1, end: 1),
    duration: AppMotion.fade,
    builder: (_, value, child) => Opacity(opacity: value, child: child),
    child: child,
  );
}

/// Set [stacked] when the control is too wide to share the line with its name.
class OptionRow extends StatelessWidget {
  const OptionRow({
    super.key,
    required this.label,
    required this.child,
    this.value,
    this.valueWidth = AppSize.optionValue,
    this.stacked = false,
  });

  final String label;
  final Widget child;
  final String? value;
  final double valueWidth;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final name = ExcludeSemantics(child: Text(label, style: AppText.body));
    final end = value == null
        ? null
        : ExcludeSemantics(
            child: Text(value!, style: AppText.body, textAlign: TextAlign.end),
          );
    if (stacked || hasLargeText(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.tight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: name),
                ?end,
              ],
            ),
            if (value == null) const SizedBox(height: AppSpace.tight),
            child,
          ],
        ),
      );
    }
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.touch),
      child: Row(
        children: [
          SizedBox(width: AppSize.optionLabel * scale, child: name),
          Expanded(child: child),
          if (end != null) SizedBox(width: valueWidth * scale, child: end),
        ],
      ),
    );
  }
}

/// Set [stacked] when the name or the value is long.
class SliderRow extends StatelessWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.divisions,
    this.valueWidth = AppSize.optionValue,
    this.stacked = false,
  });

  final String label, display;
  final double value, min, max, valueWidth;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final bool stacked;

  @override
  Widget build(BuildContext context) => OptionRow(
    label: label,
    value: display,
    valueWidth: valueWidth,
    stacked: stacked,
    child: MergeSemantics(
      child: Semantics(
        label: label,
        child: AppSlider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          display: display,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

class AppSlider extends StatelessWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.divisions,
    this.track,
  });

  final double value, min, max;
  final String display;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final Gradient? track;

  @override
  Widget build(BuildContext context) {
    final control = Ground.around(context).control;
    final accent = track == null
        ? Theme.of(context).colorScheme.primary
        : AppColors.text;
    return SizedBox(
      height: AppSize.touch,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 4,
          trackShape: _Track(track),
          activeTrackColor: accent,
          inactiveTrackColor: control,
          thumbColor: accent,
          disabledThumbColor: control,
          thumbShape: const RoundSliderThumbShape(
            enabledThumbRadius: _thumb,
            disabledThumbRadius: _thumb,
            elevation: 0,
            pressedElevation: 0,
          ),
          overlayColor: accent.withValues(alpha: .16),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
          tickMarkShape: SliderTickMarkShape.noTickMark,
          padding: EdgeInsets.zero,
        ),
        // Keeps the hidden value bubble out of the app's overlay: there it is
        // before the slider while a tool opens, and VoiceOver then reads
        // nothing in the whole app.
        child: Overlay.wrap(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            semanticFormatterCallback: (_) => display,
          ),
        ),
      ),
    );
  }
}

const _thumb = 12.0;

/// The thumb stops where its edge meets the end of the track.
class _Track extends SliderTrackShape {
  const _Track(this.gradient);

  final Gradient? gradient;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromCenter(
    center: offset + parentBox.size.center(Offset.zero),
    width: parentBox.size.width - 2 * _thumb,
    height: sliderTheme.trackHeight!,
  );

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final inner = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    );
    final rect = Rect.fromLTRB(
      inner.left - _thumb,
      inner.top,
      inner.right + _thumb,
      inner.bottom,
    );
    const round = Radius.circular(2);
    final whole = RRect.fromRectAndRadius(rect, round);
    final gradient = this.gradient;
    if (gradient != null) {
      context.canvas.drawRRect(
        whole,
        Paint()..shader = gradient.createShader(rect),
      );
      return;
    }
    context.canvas
      ..drawRRect(whole, Paint()..color = sliderTheme.inactiveTrackColor!)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(rect.left, rect.top, thumbCenter.dx, rect.bottom),
          round,
        ),
        Paint()
          ..color = isEnabled
              ? sliderTheme.activeTrackColor!
              : sliderTheme.inactiveTrackColor!,
      );
  }
}

/// Use [AppText.value] for the text of the field.
InputDecoration fieldDecoration(BuildContext context, {bool bad = false}) {
  UnderlineInputBorder line(Color color, double width) => UnderlineInputBorder(
    borderSide: BorderSide(color: color, width: width),
  );
  return InputDecoration(
    isDense: true,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(vertical: AppSpace.tile),
    enabledBorder: bad ? line(AppColors.bad, 2) : line(AppColors.control, 1),
    focusedBorder: line(
      bad ? AppColors.bad : Theme.of(context).colorScheme.primary,
      2,
    ),
  );
}

/// When [onChanged] is null, say why in [note].
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
    this.bad = false,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? note;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final onChanged = this.onChanged;
    final on = onChanged != null;
    final note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            toggled: value,
            enabled: on,
            child: Pressable(
              onTap: on ? () => onChanged(!value) : null,
              radius: AppSpace.tile,
              bleed: AppSpace.tile,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSize.touch),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: AppText.body.copyWith(
                          color: on ? null : Ground.around(context).muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.item),
                    Opacity(
                      opacity: on ? 1 : .6,
                      child: _knob(
                        context,
                        accent,
                        Ground.around(context).control,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (note != null) FieldNote(note, bad: bad),
      ],
    );
  }

  Widget _knob(BuildContext context, Color accent, Color off) =>
      AnimatedContainer(
        duration: AppMotion.less(context) ? AppMotion.fade : AppMotion.small,
        curve: AppMotion.curve,
        width: 48,
        height: 28,
        padding: const EdgeInsets.all(4),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? accent : accent.withValues(alpha: 0),
          border: Border.all(color: value ? accent : off, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? AppColors.onActive : off,
          ),
        ),
      );
}

/// Keeps its height when [text] is empty.
class FieldNote extends StatelessWidget {
  const FieldNote(this.text, {super.key, this.bad = false});

  final String text;
  final bool bad;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        if (bad) ...[
          const Icon(
            Icons.error_outline,
            size: AppSpace.item,
            color: AppColors.bad,
          ),
          const SizedBox(width: AppSpace.hair),
        ],
        Expanded(
          child: Text(
            text,
            style: AppText.label.copyWith(
              color: bad ? AppColors.bad : Ground.around(context).muted,
            ),
          ),
        ),
      ],
    ),
  );
}
