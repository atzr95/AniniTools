import 'package:flutter/material.dart';

import '../../models/prefs.dart';
import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../views/flashlight/lit_screen.dart';
import 'light_icon.dart';
import 'pressable.dart';
import 'sheet.dart';

Future<void> switchLight(BuildContext context) async {
  final light = LightController();
  if (light.isOn) return light.turnOff();
  if (light.mode == LightMode.strobe && !await confirmStrobe(context)) return;
  await light.turnOn();
  if (context.mounted) await _fillScreen(context);
}

Future<void> chooseLightMode(BuildContext context, LightMode mode) async {
  final light = LightController();
  if (light.isOn && mode == LightMode.strobe && !await confirmStrobe(context)) {
    return;
  }
  await light.setMode(mode);
  if (context.mounted) await _fillScreen(context);
}

Future<void> _fillScreen(BuildContext context) async {
  final light = LightController();
  if (light.isOn && light.mode.fillsScreen) {
    await Navigator.push(context, LitScreen.route(context));
  }
}

/// Call it before any light that flashes. True when it may start.
Future<bool> confirmStrobe(BuildContext context) async {
  final prefs = Prefs();
  if (prefs.strobeWarningSeen) return true;
  final start = await showAppQuestion(
    context,
    title: 'Flashing light',
    text:
        'Fast flashes can cause seizures in some people. '
        'Keep the light away from eyes.',
    action: 'Start',
    accent: AppColors.light,
  );
  if (start) prefs.strobeWarningSeen = true;
  return start;
}

class LightButton extends StatelessWidget {
  const LightButton({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LightController(),
    builder: (context, _) {
      final on = LightController().isOn;
      return Tooltip(
        message: 'Light',
        excludeFromSemantics: true,
        child: MergeSemantics(
          child: Semantics(
            button: true,
            label: 'Light',
            enabled: true,
            toggled: on,
            child: Pressable(
              onTap: () => switchLight(context),
              radius: AppSize.touch / 2,
              child: SizedBox.square(
                dimension: AppSize.touch,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? AppColors.light : Colors.transparent,
                    ),
                    child: Center(
                      child: LightIcon(
                        LightMode.normal,
                        on: on,
                        size: 28,
                        color: on ? AppColors.onActive : AppColors.text,
                        outline: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
