import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// [note] is for what happened by itself.
enum MessageKind { done, note, error }

/// [icon] is only for a note. [aboveButtons] is true by default on every screen
/// but the first one.
void showAppMessage(
  BuildContext context,
  String text, {
  MessageKind kind = MessageKind.done,
  IconData icon = Icons.info_outline,
  bool? aboveButtons,
}) {
  final layout = AppLayout.of(context);
  final home = !(aboveButtons ?? !(ModalRoute.of(context)?.isFirst ?? true));
  final side = math.max(layout.edge, (layout.screen.width - 400) / 2);
  final messenger = ScaffoldMessenger.of(context);
  final less = AppMotion.less(context);
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        margin: EdgeInsets.fromLTRB(
          side,
          0,
          side,
          // On a phone the Scaffold of the home screen puts it over the switch.
          AppSpace.item +
              (home
                  ? layout.wide
                        ? layout.bottom
                        : 0
                  : layout.bottom + AppSpace.tight + AppSize.button),
        ),
        padding: EdgeInsets.zero,
        elevation: 0,
        duration: Duration(seconds: kind == MessageKind.error ? 6 : 4),
        content: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: messenger.hideCurrentSnackBar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.item,
                vertical: AppSpace.tile,
              ),
              child: Row(
                children: [
                  Icon(
                    switch (kind) {
                      MessageKind.done => Icons.check,
                      MessageKind.note => icon,
                      MessageKind.error => Icons.error_outline,
                    },
                    size: AppSize.iconList,
                    color: switch (kind) {
                      MessageKind.done => AppColors.good,
                      MessageKind.note => AppColors.text,
                      MessageKind.error => AppColors.bad,
                    },
                  ),
                  const SizedBox(width: AppSpace.tile),
                  Expanded(child: Text(text)),
                ],
              ),
            ),
          ),
        ),
      ),
      snackBarAnimationStyle: AnimationStyle(
        duration: less ? AppMotion.fade : AppMotion.time,
        reverseDuration: less ? AppMotion.fade : AppMotion.small,
      ),
    );
}
