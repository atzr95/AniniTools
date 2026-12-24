import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'buttons.dart';
import 'tool_scaffold.dart';

/// While the request runs, [onAction] is null and [message] must say so, such
/// as "Starting microphone...".
class PermissionGate extends StatelessWidget {
  const PermissionGate({
    super.key,
    required this.tool,
    required this.info,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.onSettings,
    this.caption,
  });

  final Tool tool;
  final List<Widget>? info;
  final IconData icon;
  final String title, message, actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onSettings;

  /// Tabs, when only one part of the tool needs the permission.
  final Widget? caption;

  @override
  Widget build(BuildContext context) => _EmptyTool(
    tool: tool,
    info: info,
    icon: icon,
    iconColor: tool.accent,
    title: title,
    message: message,
    children: [
      ?caption,
      const SizedBox(height: AppSpace.group),
      AppButton(actionLabel, onPressed: onAction),
      const SizedBox(height: AppSpace.group),
      QuietLink('Open app settings', onPressed: onSettings),
    ],
  );
}

/// Shows [child] for up to 3 seconds before the first reading, so it must draw
/// itself without one: ToolAnswer.updating and an empty panel.
class SensorGate extends StatefulWidget {
  const SensorGate({
    super.key,
    required this.tool,
    required this.info,
    required this.sensor,
    required this.available,
    required this.missing,
    required this.child,
  });

  final Tool tool;
  final List<Widget>? info;

  /// Such as "motion sensor".
  final String sensor;

  /// SensorViewModel.isSensorAvailable and isSensorMissing.
  final bool available, missing;
  final Widget child;

  @override
  State<SensorGate> createState() => _SensorGateState();
}

class _SensorGateState extends State<SensorGate> {
  Timer? _patience;
  bool _late = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(SensorGate old) {
    super.didUpdateWidget(old);
    if (old.available != widget.available) _wait();
  }

  void _wait() {
    _patience?.cancel();
    _late = false;
    if (widget.available) return;
    _patience = Timer(
      const Duration(seconds: 3),
      () => setState(() => _late = true),
    );
  }

  @override
  void dispose() {
    _patience?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.available || !(widget.missing || _late)) return widget.child;
    return _EmptyTool(
      tool: widget.tool,
      info: widget.info,
      icon: widget.tool.icon,
      iconColor: widget.missing
          ? widget.tool.ground.control
          : widget.tool.accent,
      title: widget.missing ? 'Not on this device' : 'Waiting for a reading',
      message: widget.missing
          ? 'This device has no ${widget.sensor}.'
          : 'The ${widget.sensor} has not answered yet.',
    );
  }
}

class _EmptyTool extends StatelessWidget {
  const _EmptyTool({
    required this.tool,
    required this.info,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.children = const [],
  });

  final Tool tool;
  final List<Widget>? info;
  final IconData icon;
  final Color iconColor;
  final String title, message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    return ToolPage(
      tool: tool,
      info: info,
      children: [
        SizedBox(
          height: layout.wide ? layout.screen.height * .2 : AppSpace.tight,
        ),
        Semantics(
          header: true,
          child: TitleScale(
            child: Text(
              title,
              style: AppText.title.copyWith(fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.item),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: 120,
              maxHeight: layout.wide ? 200 : double.infinity,
            ),
            child: SizedBox.expand(
              child: Center(
                child: Icon(icon, size: AppSize.iconLight, color: iconColor),
              ),
            ),
          ),
        ),
        Text(
          message,
          // Of the tool: the ground around this widget is that of the page below.
          style: AppText.body.copyWith(color: tool.ground.muted),
          textAlign: TextAlign.center,
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSize.columnMax),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}
