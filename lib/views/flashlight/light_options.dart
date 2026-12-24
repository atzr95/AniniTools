import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kit/color_sheet.dart';
import '../../widgets/kit/controls.dart';
import '../../widgets/kit/list_row.dart';
import '../../widgets/kit/sheet.dart';

abstract class LightWidget extends StatelessWidget {
  const LightWidget({super.key});

  Widget buildLight(BuildContext context, LightController light);

  @override
  Widget build(BuildContext context) {
    final light = LightController();
    return ListenableBuilder(
      listenable: light,
      builder: (context, _) => buildLight(context, light),
    );
  }
}

class BrightnessRow extends LightWidget {
  const BrightnessRow({super.key});

  @override
  Widget buildLight(BuildContext context, LightController light) => SliderRow(
    label: 'Brightness',
    value: light.brightness,
    min: .2,
    max: 1,
    divisions: 8,
    display: '${(light.brightness * 100).round()} %',
    onChanged: light.setBrightness,
  );
}

class ScreenColorRow extends LightWidget {
  const ScreenColorRow({super.key});

  @override
  Widget buildLight(BuildContext context, LightController light) => OptionRow(
    label: 'Colour',
    child: ColorSwatches(
      colors: AppColors.screenLight,
      selected: light.screenColor,
      onChanged: light.setScreenColor,
      onOwn: () => showColorSheet(
        context,
        color: light.screenColor,
        onChanged: light.setScreenColor,
      ),
    ),
  );
}

class AutoOffRow extends LightWidget {
  const AutoOffRow({super.key});

  static String _name(int? minutes) => minutes == null ? 'Off' : '$minutes min';

  @override
  Widget buildLight(BuildContext context, LightController light) => ListRow(
    label: 'Auto-off',
    value: _name(light.autoOffMinutes),
    end: RowEnd.more,
    lineAbove: false,
    onTap: () async {
      final choice = await showAppMenu<int?>(
        context,
        title: 'Auto-off',
        night: light.isOn && light.mode == LightMode.red,
        choices: [
          for (final minutes in const [null, 5, 10, 15, 30])
            (minutes, _name(minutes)),
        ],
        selected: light.autoOffMinutes,
      );
      if (choice != null) light.setAutoOff(choice.value);
    },
  );
}

class LightTimeLeft extends StatefulWidget {
  const LightTimeLeft({super.key, required this.style});

  final TextStyle style;

  @override
  State<LightTimeLeft> createState() => _LightTimeLeftState();
}

class _LightTimeLeftState extends State<LightTimeLeft> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = LightController().timeLeft ?? Duration.zero;
    final seconds = (left.inSeconds % 60).toString().padLeft(2, '0');
    return Text('${left.inMinutes}:$seconds left', style: widget.style);
  }
}

Color lampColor(LightMode mode) => switch (mode) {
  LightMode.red => AppColors.redText,
  LightMode.screen => LightController().screenColor,
  _ => AppColors.light,
};
