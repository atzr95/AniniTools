import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kit/buttons.dart';
import '../../widgets/kit/light_icon.dart';
import '../../widgets/kit/pressable.dart';
import '../../widgets/kit/sheet.dart';
import 'light_options.dart';

/// The phone's own brightness does the dimming.
class LitScreen extends StatefulWidget {
  const LitScreen({super.key});

  static Route<void> route(BuildContext context) {
    final less = AppMotion.less(context);
    return PageRouteBuilder<void>(
      transitionDuration: less ? AppMotion.fade : AppMotion.time,
      reverseTransitionDuration: less ? AppMotion.fade : AppMotion.small,
      pageBuilder: (_, _, _) => const LitScreen(),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  State<LitScreen> createState() => _LitScreenState();
}

class _LitScreenState extends State<LitScreen> {
  final _light = LightController();
  bool _options = false;

  @override
  void initState() {
    super.initState();
    _light.addListener(_changed);
  }

  @override
  void dispose() {
    _light.removeListener(_changed);
    super.dispose();
  }

  void _show(bool options) => setState(() => _options = options);

  void _changed() {
    if (_light.isOn) return setState(() {});
    _light.removeListener(_changed);
    final self = ModalRoute.of(context);
    // Two fast taps on a mode can open two of these, and one closes both.
    if (!(self?.isActive ?? false)) return;
    // An open auto-off sheet closes with it.
    Navigator.of(context)
      ..popUntil((route) => route == self)
      ..pop();
  }

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final red = _light.mode == LightMode.red;
    final color = red ? AppColors.redLight : _light.screenColor;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        _options ? _show(false) : _light.turnOff();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: color.computeLuminance() > .4
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: color,
          body: Stack(
            children: [
              if (_options)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: () => _show(false),
                  ),
                ),
              // Near the button of the Light page, so the finger does not move.
              Align(
                alignment: const Alignment(0, -.1),
                child: _maybeNight(red, _offButton()),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: _maybeNight(
                  red,
                  _options
                      ? _panel(layout)
                      : Padding(
                          padding: EdgeInsets.only(
                            bottom: layout.bottom + AppSpace.tight,
                          ),
                          child: _optionsButton(),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _maybeNight(bool night, Widget child) =>
      night ? NightFilter(child: child) : child;

  Widget _offButton() => Semantics(
    button: true,
    label: 'Turn off ${_light.mode.fullName}',
    excludeSemantics: true,
    onTap: _light.turnOff,
    child: SizedBox.square(
      dimension: AppSize.lightLit,
      child: Pressable(
        onTap: _light.turnOff,
        ground: AppColors.background,
        radius: AppSize.lightLit / 2,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.tight),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                LightIcon(
                  _light.mode,
                  on: true,
                  size: AppSize.iconLight,
                  color: AppColors.text,
                ),
                const SizedBox(height: AppSpace.tight),
                const Text('Turn off', style: AppText.body),
                if (_light.timeLeft != null) ...[
                  const SizedBox(height: AppSpace.tight),
                  LightTimeLeft(
                    style: AppText.label.copyWith(color: AppColors.text),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _optionsButton() => RoundIconButton(
    Icons.tune,
    label: '${_light.mode.fullName} options',
    size: AppSize.button,
    ground: AppColors.background,
    onPressed: () => _show(true),
  );

  Widget _panel(AppLayout layout) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: AppSize.sheetMax,
      maxHeight: layout.screen.height * .45,
    ),
    child: Material(
      color: AppColors.background,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.group,
          AppSpace.tight,
          AppSpace.group,
          layout.bottom + AppSpace.tight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: 'Close ${_light.mode.fullName} options',
              excludeSemantics: true,
              onTap: () => _show(false),
              child: Pressable(
                onTap: () => _show(false),
                radius: AppSpace.tile,
                bleed: AppSpace.tile,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSize.touch),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _light.mode.fullName,
                          style: AppText.bodyMuted,
                        ),
                      ),
                      const Icon(Icons.expand_more, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ),
            ),
            if (_light.mode == LightMode.screen) const ScreenColorRow(),
            const BrightnessRow(),
            const AutoOffRow(),
          ],
        ),
      ),
    ),
  );
}
