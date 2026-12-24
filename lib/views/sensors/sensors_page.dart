import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/reporting_preferences.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import '../privacy_dialog.dart';
import 'sensor_tiles.dart';

/// Never asks for a permission by itself.
class SensorsPage extends StatefulWidget {
  const SensorsPage({super.key, required this.active});

  /// True while the page is on screen.
  final bool active;

  @override
  State<SensorsPage> createState() => _SensorsPageState();
}

class _SensorsPageState extends State<SensorsPage> {
  // On an iPhone pressure can ask for access to motion data, and proximity turns
  // the screen dark under a hand. No tile here shows them.
  final _model = SensorViewModel(
    without: defaultTargetPlatform == TargetPlatform.iOS
        ? const {'pressure', 'proximity'}
        : const {},
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _model.resume();
  }

  @override
  void didUpdateWidget(SensorsPage old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    widget.active ? _model.resume() : _model.pause();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    void about() =>
        showAboutSheet(context, context.read<ReportingPreferences>());
    return ChangeNotifierProvider.value(
      value: _model,
      child: ClipRect(
        clipper: const _PageClipper(),
        child: SingleChildScrollView(
          // Its own name, or it would share its saved place with the PageView.
          key: const PageStorageKey('sensors'),
          clipBehavior: Clip.none,
          padding: EdgeInsets.only(
            top: layout.wide ? AppSpace.tight : 0,
            bottom: layout.wide ? layout.bottom : AppSpace.hair,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: PageTitle('Sensors')),
                  // A touch past the page edge does not reach the icon, so its
                  // area is wider on the other side.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: about,
                    child: Transform.translate(
                      offset: const Offset(AppSpace.tile, 0),
                      child: RoundIconButton(
                        Icons.info_outline,
                        label: 'About AniniTools',
                        color: AppColors.textMuted,
                        onPressed: about,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: layout.headingGap),
              const SensorTiles(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Side room for the info button and a focus ring, which pass the tiles.
class _PageClipper extends CustomClipper<Rect> {
  const _PageClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-AppSpace.item, 0, size.width + AppSpace.item, size.height);

  @override
  bool shouldReclip(_PageClipper old) => false;
}
