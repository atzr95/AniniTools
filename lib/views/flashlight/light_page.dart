import 'package:flutter/material.dart';

import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/compass_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'concert_tile.dart';
import 'glance_tiles.dart';
import 'light_options.dart';
import 'sos_dialog.dart';

class LightPage extends StatefulWidget {
  const LightPage({super.key, required this.active});

  /// True while the page is on screen.
  final bool active;

  @override
  State<LightPage> createState() => _LightPageState();
}

class _LightPageState extends State<LightPage> {
  final _model = CompassViewModel();

  @override
  void initState() {
    super.initState();
    if (widget.active) _model.startSensors();
  }

  @override
  void didUpdateWidget(LightPage old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    widget.active ? _model.startSensors() : _model.pauseSensors();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final tools = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // The dials move up to 30 times a second; the rest of the page rests.
      children: [
        RepaintBoundary(child: GlanceTiles(model: _model)),
        RepaintBoundary(child: ConcertTile(active: widget.active)),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        // The ground of a pressed row passes the words.
        clipBehavior: Clip.none,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: EdgeInsets.only(
              top: layout.short ? 0 : AppSpace.tight,
              bottom: layout.wide ? layout.bottom : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: layout.wide
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.spaceBetween,
              children: layout.wide
                  // In line with the title and the rows of Sensors.
                  ? [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSize.touch,
                        ),
                        child: const Align(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          child: PageTitle('Light'),
                        ),
                      ),
                      SizedBox(height: layout.headingGap),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: layout.lightArea,
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // As high as the option row: the light is midway.
                            SizedBox(height: AppSize.touch + AppSpace.group),
                            Center(child: _LightDisc()),
                            _LightOptions(),
                          ],
                        ),
                      ),
                      SizedBox(height: layout.tileGap),
                      tools,
                    ]
                  : [
                      tools,
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: AppSpace.item),
                          const Center(child: _LightDisc()),
                          SizedBox(
                            height: layout.short
                                ? AppSpace.tile
                                : AppSpace.group,
                          ),
                          const _LightOptions(),
                          const SizedBox(height: AppSpace.group),
                        ],
                      ),
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LightDisc extends LightWidget {
  const _LightDisc();

  @override
  Widget buildLight(BuildContext context, LightController light) =>
      TweenAnimationBuilder<double>(
        tween: Tween(end: light.isOn ? 1 : 0),
        duration: AppMotion.less(context)
            ? Duration.zero
            : Duration(milliseconds: light.isOn ? 460 : 280),
        curve: light.isOn
            ? const Cubic(.2, .8, .2, 1)
            : const Cubic(.4, 0, .6, 1),
        builder: (context, lit, _) => _disc(context, light, lit),
      );

  Widget _disc(BuildContext context, LightController light, double lit) {
    final on = light.isOn, mode = light.mode;
    final lamp = lampColor(mode);
    // The light passes the words on this part of its way.
    final ink = Color.lerp(
      AppColors.text,
      AppColors.onActive,
      const Interval(.4, .65).transform(lit),
    )!;
    final size = AppLayout.of(context).light;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        toggled: on,
        label: mode.fullName,
        child: SizedBox.square(
          dimension: size,
          child: Pressable(
            onTap: () => switchLight(context),
            radius: size / 2,
            // Changes under the light, just before that has filled the disc.
            ground: on && lit > .9 ? lamp : LampColors.ground(lamp),
            pressed: on ? LampColors.pressed(lamp) : AppColors.raised,
            border: Border.all(
              color: on ? lamp : LampColors.ring(lamp),
              width: 3,
            ),
            child: CustomPaint(
              painter: _Pour(lit, lamp),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.tile),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      LightIcon(
                        mode,
                        on: on,
                        size: 104,
                        color: on ? AppColors.onActive : LampColors.icon(lamp),
                      ),
                      const SizedBox(height: AppSpace.tight),
                      Text(
                        on ? 'On' : 'Off',
                        style: (on ? AppText.bodyStrong : AppText.body)
                            .copyWith(color: ink),
                      ),
                      if (light.timeLeft != null)
                        LightTimeLeft(style: AppText.body.copyWith(color: ink)),
                    ],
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

/// Gone when the disc is full, so the ground can answer a finger.
class _Pour extends CustomPainter {
  const _Pour(this.lit, this.lamp);

  final double lit;
  final Color lamp;

  @override
  void paint(Canvas canvas, Size size) {
    if (lit == 0 || lit == 1) return;
    canvas.drawCircle(
      Offset(size.width / 2, size.height * .34),
      size.width * .75 * lit,
      Paint()..color = lamp,
    );
  }

  @override
  bool shouldRepaint(_Pour old) => old.lit != lit || old.lamp != lamp;
}

class _LightOptions extends LightWidget {
  const _LightOptions();

  @override
  Widget buildLight(BuildContext context, LightController light) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Keeps its height without an option, so the modes do not move.
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.touch),
        child: switch (light.mode) {
          LightMode.normal => null,
          LightMode.strobe => SliderRow(
            label: 'Flashes',
            value: light.strobeFrequency,
            min: 1,
            max: 20,
            divisions: 19,
            display: '${light.strobeFrequency.round()} Hz',
            onChanged: light.setStrobeFrequency,
          ),
          LightMode.sos => ListRow(
            label: 'Message',
            value: light.sosMessage,
            end: RowEnd.more,
            lineAbove: false,
            onTap: () => showSosDialog(context),
          ),
          LightMode.red => const BrightnessRow(),
          LightMode.screen => const ScreenColorRow(),
        },
      ),
      const SizedBox(height: AppSpace.group),
      SegmentedBar<LightMode>(
        segments: [
          for (final mode in LightMode.values)
            if (light.torchAvailable || mode.fillsScreen)
              Segment(
                mode,
                mode.label,
                icon: mode == LightMode.sos
                    ? Icon(Icons.sos, color: lampColor(mode))
                    : LightIcon(
                        mode,
                        on: false,
                        size: AppSize.icon,
                        color: lampColor(mode),
                      ),
                semanticLabel: mode.fullName,
              ),
        ],
        selected: light.mode,
        onChanged: (mode) => chooseLightMode(context, mode),
      ),
      // In the gap under the bar, so nothing moves when the torch is found.
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.group),
        child: light.torchAvailable
            ? null
            : const Padding(
                padding: EdgeInsets.only(top: AppSpace.tight),
                child: Text(
                  'No torch on this device',
                  style: AppText.label,
                  textAlign: TextAlign.center,
                ),
              ),
      ),
      const AutoOffRow(),
    ],
  );
}
