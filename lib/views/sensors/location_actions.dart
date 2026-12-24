import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/kit/kit.dart';

class LocationActions extends StatelessWidget {
  const LocationActions({
    super.key,
    required this.allowed,
    required this.serviceOff,
    this.busy = false,
    required this.onStart,
    required this.onAppSettings,
    required this.onLocationSettings,
  });

  final bool allowed, serviceOff;
  final bool busy;
  final VoidCallback onStart;
  final VoidCallback onAppSettings, onLocationSettings;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (allowed && serviceOff)
        AppButton(
          'Open location settings',
          kind: AppButtonKind.plain,
          onPressed: onLocationSettings,
        )
      else
        AppButton(
          allowed ? 'Try again' : 'Enable location',
          kind: AppButtonKind.plain,
          onPressed: busy ? null : onStart,
        ),
      const SizedBox(height: AppSpace.group),
      if (allowed && serviceOff)
        QuietLink('Try again', onPressed: onStart)
      else
        // After "Don't Allow" the phone may never ask again.
        QuietLink('Open app settings', onPressed: onAppSettings),
    ],
  );
}
