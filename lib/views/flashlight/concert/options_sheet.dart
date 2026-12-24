import 'package:flutter/material.dart';

import '../../../models/text_style_config.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/kit/kit.dart';
import 'concert_settings.dart';

/// Stays under [top], so the preview can be seen. [offset] is the scroll start.
Future<void> showConcertOptions(
  BuildContext context,
  ConcertSettings settings, {
  required double top,
  double offset = 0,
}) async {
  final scroll = ScrollController(initialScrollOffset: offset);
  final background = await showAppLayer<double>(
    context,
    dim: false,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        top: top,
        bottom: AppLayout.of(context).wide ? AppSpace.group : 0,
      ),
      child: PrimaryScrollController(
        controller: scroll,
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => Theme(
            data: appTheme(settings.accent),
            child: AppSheet(
              title: 'Motion and size',
              children: _groups(
                settings,
                () => Navigator.pop(context, scroll.offset),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (background == null || !context.mounted) return;
  // The colours take the place of this sheet, then it comes back.
  await showColorSheet(
    context,
    title: 'Background',
    color: settings.backgroundColor,
    quick: AppColors.signGround,
    onChanged: (color) =>
        settings.change(() => settings.backgroundColor = color),
  );
  if (!context.mounted) return;
  return showConcertOptions(context, settings, top: top, offset: background);
}

List<Widget> _groups(ConcertSettings s, VoidCallback onBackground) => [
  OptionGroup(
    'Motion',
    children: [
      _choice(
        'Scroll',
        ScrollDirection.values,
        s.scrollDirection,
        (v) => v == ScrollDirection.horizontal ? 'Horizontal' : 'Vertical',
        (v) => s.change(() => s.scrollDirection = v),
      ),
      SliderRow(
        label: 'Speed',
        value: s.scrollSpeed,
        min: .5,
        max: 3,
        divisions: 10,
        display: '${s.scrollSpeed.toStringAsFixed(1)}×',
        onChanged: (v) => s.change(() => s.scrollSpeed = v),
      ),
      if (s.textStyle == TextDisplayStyle.normal)
        _choice(
          'Effect',
          EffectMode.values,
          s.effectMode,
          (v) => switch (v) {
            EffectMode.none => 'None',
            EffectMode.pulse => 'Pulse',
            EffectMode.sparkle => 'Sparkle',
          },
          (v) => s.change(() => s.effectMode = v),
        ),
      _choice(
        'Screen',
        ScreenOrientation.values,
        s.orientation,
        (v) => switch (v) {
          ScreenOrientation.auto => 'Auto',
          ScreenOrientation.portrait => 'Portrait',
          ScreenOrientation.landscape => 'Landscape',
        },
        (v) => s.change(() => s.orientation = v),
        stacked: true,
      ),
    ],
  ),
  ..._style(s),
  OptionGroup(
    'Colour',
    children: [
      const SizedBox(height: AppSpace.hair),
      SegmentedBar(
        ground: AppColors.background,
        segments: const [
          Segment(ColorMode.solid, 'Solid'),
          Segment(ColorMode.gradient, 'Gradient'),
          Segment(ColorMode.rainbow, 'Rainbow'),
        ],
        selected: s.colorMode,
        onChanged: (v) => s.change(() => s.colorMode = v),
      ),
      const SizedBox(height: AppSpace.hair),
      // The rainbow brings its own background.
      if (s.colorMode != ColorMode.rainbow) ...[
        SwitchRow(
          label: 'Custom background',
          value: s.useCustomBackground,
          onChanged: (v) => s.change(() => s.useCustomBackground = v),
        ),
        if (s.useCustomBackground)
          ListRow(
            label: 'Background colour',
            valueWidget: _Dot(s.backgroundColor),
            end: RowEnd.next,
            lineAbove: false,
            onTap: onBackground,
          ),
      ],
    ],
  ),
  OptionGroup(
    'Beat',
    children: [
      SwitchRow(
        label: 'Follow the beat',
        value: s.beatSync,
        onChanged: (v) => s.change(() => s.beatSync = v),
      ),
      if (s.beatSync) ...[
        BeatSensitivityRow(s),
        SliderRow(
          label: 'Flashes',
          value: s.strobeFrequency,
          min: .5,
          max: 10,
          divisions: 19,
          display: 'Up to ${s.strobeFrequency.toStringAsFixed(1)} Hz',
          stacked: true,
          onChanged: (v) => s.change(() => s.strobeFrequency = v),
        ),
      ],
    ],
  ),
];

class BeatSensitivityRow extends StatelessWidget {
  const BeatSensitivityRow(this.settings, {super.key});

  final ConcertSettings settings;

  @override
  Widget build(BuildContext context) => SliderRow(
    label: 'Sensitivity',
    value: settings.beatSensitivity,
    min: 0,
    max: 1,
    divisions: 20,
    display: settings.beatSensitivity < .33
        ? 'Low'
        : settings.beatSensitivity < .67
        ? 'Medium'
        : 'High',
    valueWidth: 72,
    onChanged: (v) => settings.change(() => settings.beatSensitivity = v),
  );
}

List<Widget> _style(ConcertSettings s) {
  final size = SliderRow(
    label: 'Size',
    value: s.fontSize,
    min: 36,
    max: 144,
    divisions: 18,
    display: '${s.fontSize.round()}',
    onChanged: (v) => s.change(() => s.fontSize = v),
  );
  final (name, rows) = switch (s.textStyle) {
    TextDisplayStyle.normal => ('Text', [size]),
    TextDisplayStyle.ledMatrix => ('LED', _led(s, s.led)),
    TextDisplayStyle.neon => ('Neon', [size, ..._neon(s, s.neon)]),
    TextDisplayStyle.sevenSegment => ('7-segment', _segment(s, s.sevenSegment)),
    TextDisplayStyle.pixel => ('Pixel', _pixel(s, s.pixel)),
    TextDisplayStyle.stadium => ('Bulb', _bulb(s, s.stadium)),
  };
  return [OptionGroup(name, children: rows)];
}

List<Widget> _led(ConcertSettings s, LEDMatrixConfig c) {
  void set(LEDMatrixConfig next) => s.change(() => s.led = next);
  return [
    _choice(
      'Size',
      LEDDotSize.values,
      c.dotSize,
      (v) => v.displayName,
      (v) => set(c.copyWith(dotSize: v)),
    ),
    _choice(
      'Shape',
      LEDDotShape.values,
      c.dotShape,
      (v) => v.displayName,
      (v) => set(c.copyWith(dotShape: v)),
    ),
    _percent('Unlit dots', c.unlitOpacity, (
      0,
      .3,
      6,
    ), (v) => set(c.copyWith(unlitOpacity: v))),
    SwitchRow(
      label: 'Emoji in their own colour',
      value: c.useEmojiColors,
      onChanged: (v) => set(c.copyWith(useEmojiColors: v)),
    ),
  ];
}

List<Widget> _neon(ConcertSettings s, NeonGlowConfig c) {
  void set(NeonGlowConfig next) => s.change(() => s.neon = next);
  return [
    _choice(
      'Glow',
      NeonGlowIntensity.values,
      c.intensity,
      (v) => v.displayName,
      (v) => set(c.copyWith(intensity: v)),
    ),
    _choice(
      'Flicker',
      NeonFlickerMode.values,
      c.flickerMode,
      (v) => v.displayName,
      (v) => set(c.copyWith(flickerMode: v)),
    ),
    SwitchRow(
      label: 'Pulsing glow',
      value: c.pulseGlow,
      onChanged: (v) => set(c.copyWith(pulseGlow: v)),
    ),
  ];
}

List<Widget> _segment(ConcertSettings s, SevenSegmentConfig c) {
  void set(SevenSegmentConfig next) => s.change(() => s.sevenSegment = next);
  return [
    _choice(
      'Ends',
      SegmentStyle.values,
      c.style,
      (v) => v.displayName,
      (v) => set(c.copyWith(style: v)),
    ),
    _choice(
      'Thickness',
      SegmentThickness.values,
      c.thickness,
      (v) => v.displayName,
      (v) => set(c.copyWith(thickness: v)),
    ),
    _percent('Unlit parts', c.offSegmentOpacity, (
      0,
      .3,
      6,
    ), (v) => set(c.copyWith(offSegmentOpacity: v))),
  ];
}

List<Widget> _pixel(ConcertSettings s, PixelRetroConfig c) {
  void set(PixelRetroConfig next) => s.change(() => s.pixel = next);
  return [
    _choice(
      'Size',
      PixelSize.values,
      c.pixelSize,
      (v) => v.displayName,
      (v) => set(c.copyWith(pixelSize: v)),
      stacked: true,
    ),
    SwitchRow(
      label: 'Scan lines',
      value: c.showScanlines,
      onChanged: (v) => set(c.copyWith(showScanlines: v)),
    ),
    if (c.showScanlines)
      _percent('Strength', c.scanlineOpacity, (
        .1,
        .6,
        5,
      ), (v) => set(c.copyWith(scanlineOpacity: v))),
    SwitchRow(
      label: 'Dark edges, like an old TV',
      value: c.showCrtCurve,
      onChanged: (v) => set(c.copyWith(showCrtCurve: v)),
    ),
    SwitchRow(
      label: 'Colour shift',
      value: c.chromaShift,
      onChanged: (v) => set(c.copyWith(chromaShift: v)),
    ),
  ];
}

List<Widget> _bulb(ConcertSettings s, StadiumBulbConfig c) {
  void set(StadiumBulbConfig next) => s.change(() => s.stadium = next);
  return [
    _choice(
      'Size',
      BulbSize.values,
      c.bulbSize,
      (v) => v.displayName,
      (v) => set(c.copyWith(bulbSize: v)),
      stacked: true,
    ),
    _choice(
      'Spacing',
      BulbSpacing.values,
      c.bulbSpacing,
      (v) => v.displayName,
      (v) => set(c.copyWith(bulbSpacing: v)),
    ),
    SwitchRow(
      label: 'Sockets',
      value: c.showSocket,
      onChanged: (v) => set(c.copyWith(showSocket: v)),
    ),
    SwitchRow(
      label: 'Warm light',
      value: c.warmTint,
      onChanged: (v) => set(c.copyWith(warmTint: v)),
    ),
    SwitchRow(
      label: 'Glow',
      value: c.showGlow,
      onChanged: (v) => set(c.copyWith(showGlow: v)),
    ),
    if (c.showGlow)
      _percent('Strength', c.glowIntensity, (
        .2,
        1,
        8,
      ), (v) => set(c.copyWith(glowIntensity: v))),
    _percent('Unlit bulbs', c.unlitOpacity, (
      0,
      .3,
      6,
    ), (v) => set(c.copyWith(unlitOpacity: v))),
  ];
}

Widget _choice<T>(
  String label,
  List<T> values,
  T selected,
  String Function(T) name,
  ValueChanged<T> onChanged, {
  bool stacked = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
  child: OptionRow(
    label: label,
    stacked: stacked,
    child: SegmentedBar(
      ground: AppColors.background,
      segments: [
        for (final value in values)
          Segment(value, name(value), semanticLabel: '$label, ${name(value)}'),
      ],
      selected: selected,
      onChanged: onChanged,
    ),
  ),
);

Widget _percent(
  String label,
  double value,
  (double min, double max, int steps) range,
  ValueChanged<double> onChanged,
) => SliderRow(
  label: label,
  value: value,
  min: range.$1,
  max: range.$2,
  divisions: range.$3,
  display: '${(value * 100).round()} %',
  onChanged: onChanged,
);

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.icon,
    height: AppSize.icon,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: color.computeLuminance() < .05
          ? Border.all(width: 2, color: AppColors.control)
          : null,
    ),
  );
}
