import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'controls.dart';
import 'pressable.dart';
import 'sheet.dart';

/// [onOwn] adds "your own colour" as the last one.
class ColorSwatches extends StatelessWidget {
  const ColorSwatches({
    super.key,
    required this.colors,
    required this.selected,
    required this.onChanged,
    this.onOwn,
    this.columns = 5,
  });

  final List<(Color, String)> colors;

  /// Null when none is chosen, as with a rainbow.
  final Color? selected;
  final ValueChanged<Color> onChanged;
  final VoidCallback? onOwn;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final onOwn = this.onOwn;
    final chosen = selected?.toARGB32();
    final own = chosen != null && !colors.any((c) => c.$1.toARGB32() == chosen);
    final items = [
      for (final (color, name) in colors)
        _swatch(
          color,
          name,
          color.toARGB32() == chosen,
          () => onChanged(color),
        ),
      if (onOwn != null)
        _swatch(own ? selected : null, 'Custom colour', own, onOwn),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var start = 0; start < items.length; start += columns)
          Row(
            children: [
              for (var i = start; i < start + columns; i++)
                Expanded(child: i < items.length ? items[i] : const SizedBox()),
            ],
          ),
      ],
    );
  }

  Widget _swatch(Color? color, String name, bool chosen, VoidCallback onTap) =>
      Semantics(
        label: name,
        button: true,
        selected: chosen,
        child: Pressable(
          onTap: onTap,
          radius: AppSpace.tile,
          pressed: Colors.transparent,
          child: SizedBox(
            height: AppSize.touch,
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: chosen ? AppColors.text : Colors.transparent,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    // A dark colour on the dark page still has an edge.
                    border: color == null || color.computeLuminance() < .05
                        ? Border.all(width: 2, color: AppColors.control)
                        : null,
                  ),
                  child: color == null
                      ? const Icon(
                          Icons.add,
                          size: AppSize.iconList,
                          color: AppColors.text,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      );
}

/// [quick] is for a colour that has no swatches on its own screen.
Future<void> showColorSheet(
  BuildContext context, {
  String title = 'Custom colour',
  required Color color,
  required ValueChanged<Color> onChanged,
  List<(Color, String)> quick = const [],
}) {
  // Kept apart from the colour: white and black have no hue of their own.
  var hsv = HSVColor.fromColor(color);
  var chosen = color;
  return showAppSheet<void>(
    context,
    title: title,
    dim: false, // The colour shows at work behind it.
    builder: (context, setSheetState) {
      void pick(Color next, HSVColor position) {
        setSheetState(() {
          chosen = next;
          hsv = position;
        });
        onChanged(next);
      }

      void mix(HSVColor next) => pick(next.toColor(), next);

      Color at(double strength, double brightness) =>
          HSVColor.fromAHSV(1, hsv.hue, strength, brightness).toColor();
      String percent(double value) => '${(value * 100).round()} %';

      Widget slider(
        String name,
        double value,
        String display,
        List<Color> track,
        ValueChanged<double> onChanged, {
        double max = 1,
      }) => MergeSemantics(
        child: Semantics(
          label: name,
          child: AppSlider(
            value: value,
            min: 0,
            max: max,
            display: display,
            track: LinearGradient(colors: track),
            onChanged: onChanged,
          ),
        ),
      );

      return [
        if (quick.isNotEmpty) ...[
          ColorSwatches(
            colors: quick,
            selected: chosen,
            onChanged: (next) => pick(next, HSVColor.fromColor(next)),
          ),
          const SizedBox(height: AppSpace.tight),
        ],
        Row(
          children: [
            Container(
              width: AppSize.touch,
              height: AppSize.touch,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: chosen,
                border: chosen.computeLuminance() < .05
                    ? Border.all(width: 2, color: AppColors.control)
                    : null,
              ),
            ),
            const SizedBox(width: AppSpace.item),
            Expanded(
              child: Column(
                children: [
                  slider(
                    'Colour',
                    hsv.hue,
                    '${hsv.hue.round()} degrees',
                    [
                      for (var hue = 0.0; hue <= 360; hue += 60)
                        HSVColor.fromAHSV(1, hue, .6, 1).toColor(),
                    ],
                    // White and black show no hue, so give them some.
                    (hue) => mix(
                      HSVColor.fromAHSV(
                        1,
                        hue,
                        hsv.saturation < .05 ? .48 : hsv.saturation,
                        hsv.value < .05 ? 1 : hsv.value,
                      ),
                    ),
                    max: 360,
                  ),
                  slider('Strength', hsv.saturation, percent(hsv.saturation), [
                    at(0, 1),
                    at(1, 1),
                  ], (value) => mix(hsv.withSaturation(value))),
                  slider('Brightness', hsv.value, percent(hsv.value), [
                    at(hsv.saturation, 0),
                    at(hsv.saturation, 1),
                  ], (value) => mix(hsv.withValue(value))),
                ],
              ),
            ),
          ],
        ),
      ];
    },
  );
}
