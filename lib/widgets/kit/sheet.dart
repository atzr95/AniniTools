import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'buttons.dart';
import 'list_row.dart';

/// [builder] gives an [AppSheet]. Null as the result means Cancel.
///
/// Pass `tool.active` as [accent] when [context] is above the ToolScaffold, as
/// in the state of a screen. [night] is for use while the red light is on.
Future<T?> showAppLayer<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color? accent,
  bool night = false,
  bool dim = true,
}) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final less = AppMotion.less(context);
  return navigator.push(
    _LayerRoute<T>(
      less: less,
      barrierColor: dim ? AppColors.scrim : Colors.transparent,
      pageBuilder: (context, _, _) {
        // The accent of the screen, but always the dark ground.
        final sheet = Builder(
          builder: (context) => Theme(
            data: appTheme(accent ?? Theme.of(context).colorScheme.primary),
            child: Builder(builder: builder),
          ),
        );
        return themes.wrap(night ? NightFilter(child: sheet) : sheet);
      },
      transitionBuilder: (context, animation, _, child) {
        final curved = animation.drive(CurveTween(curve: AppMotion.curve));
        if (less) return FadeTransition(opacity: curved, child: child);
        if (!AppLayout.of(context).wide) {
          return SlideTransition(
            position: curved.drive(
              Tween(begin: const Offset(0, 1), end: Offset.zero),
            ),
            child: child,
          );
        }
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: curved.drive(Tween(begin: .96, end: 1)),
            child: child,
          ),
        );
      },
    ),
  );
}

class _LayerRoute<T> extends RawDialogRoute<T> {
  _LayerRoute({
    required super.pageBuilder,
    required super.transitionBuilder,
    required super.barrierColor,
    required this.less,
  }) : super(
         barrierLabel: 'Close',
         transitionDuration: less ? AppMotion.fade : AppMotion.time,
       );

  final bool less;

  @override
  Duration get reverseTransitionDuration =>
      less ? AppMotion.fade : AppMotion.small;
}

class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.children,
    this.icon,
    this.iconColor = AppColors.light,
    this.onBack,
    this.buttons,
    this.low = false,
  });

  final String title;
  final List<Widget> children;
  final IconData? icon;
  final Color iconColor;

  /// For a sheet that took the place of another.
  final VoidCallback? onBack;

  /// One Done when null. Else a [ButtonRow] with Cancel first.
  final Widget? buttons;

  /// At the bottom of a tablet too, so what it changes stays in view.
  final bool low;

  /// Lower than this it scrolls as a whole: a small phone with the keyboard.
  static const _smallest = 320.0;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    const round = Radius.circular(AppRadius.sheet);
    final onBack = this.onBack, icon = this.icon;
    final heading = Padding(
      padding: EdgeInsets.fromLTRB(
        onBack == null ? AppSpace.group : AppSpace.tile,
        onBack == null ? AppSpace.group : AppSpace.tile,
        AppSpace.group,
        onBack == null ? AppSpace.tile : 0,
      ),
      child: Row(
        children: [
          if (onBack != null)
            RoundIconButton(Icons.arrow_back, label: 'Back', onPressed: onBack)
          else if (icon != null) ...[
            Icon(icon, size: AppSize.icon, color: iconColor),
            const SizedBox(width: AppSpace.tight),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: AppText.value.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.group),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    final foot = Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.group,
        buttons == null ? AppSpace.item : AppSpace.group,
        AppSpace.group,
        layout.wide
            ? AppSpace.group
            : (keyboard > 0 ? 0 : layout.bottom) + AppSpace.item,
      ),
      child:
          buttons ??
          AppButton(
            'Done',
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.maybePop(context),
          ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: AnimatedPadding(
        duration: AppMotion.press,
        padding: EdgeInsets.only(
          bottom: keyboard + (layout.wide && low ? AppSpace.group : 0),
        ),
        child: Align(
          alignment: layout.wide && !low
              ? Alignment.center
              : Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: layout.wide ? AppSize.sheetMax : double.infinity,
              maxHeight: layout.screen.height * .85,
            ),
            child: Material(
              color: AppColors.surface,
              clipBehavior: Clip.antiAlias,
              borderRadius: layout.wide
                  ? const BorderRadius.all(round)
                  : const BorderRadius.vertical(top: round),
              child: LayoutBuilder(
                builder: (context, box) => box.maxHeight < _smallest
                    ? SingleChildScrollView(
                        child: Column(children: [heading, body, foot]),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          heading,
                          Flexible(child: SingleChildScrollView(child: body)),
                          foot,
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required List<Widget> Function(
    BuildContext context,
    StateSetter setSheetState,
  )
  builder,
  IconData? icon,
  Color? iconColor,
  Color? accent,
  bool night = false,
  bool dim = true,
}) => showAppLayer<T>(
  context,
  accent: accent,
  night: night,
  dim: dim,
  builder: (_) => StatefulBuilder(
    builder: (context, setSheetState) => AppSheet(
      title: title,
      icon: icon,
      iconColor: iconColor ?? AppColors.light,
      low: !dim,
      children: builder(context, setSheetState),
    ),
  ),
);

/// Returns a record, so a choice of null is not the same as closing the menu.
Future<({T value})?> showAppMenu<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> choices,
  required T selected,
  bool night = false,
}) => showAppLayer<({T value})>(
  context,
  night: night,
  builder: (context) => AppSheet(
    title: title,
    children: [
      for (final (value, name) in choices)
        ListRow(
          label: name,
          height: AppSize.button,
          selected: value == selected,
          end: value == selected ? RowEnd.check : RowEnd.none,
          onTap: () => Navigator.pop(context, (value: value)),
        ),
    ],
  ),
);

/// [problem] is for a failure that has a way out, such as "Try again".
Future<bool> showAppQuestion(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
  bool problem = false,
  Color? accent,
}) async =>
    await showAppLayer<bool>(
      context,
      accent: accent,
      builder: (context) => AppSheet(
        title: title,
        icon: problem ? Icons.error_outline : Icons.warning,
        iconColor: problem ? AppColors.bad : AppColors.light,
        buttons: ButtonRow([
          AppButton(
            'Cancel',
            kind: AppButtonKind.plain,
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(action, onPressed: () => Navigator.pop(context, true)),
        ]),
        children: [Text(text, style: AppText.bodyMuted)],
      ),
    ) ??
    false;

Future<void> showToolInfo(
  BuildContext context,
  Tool tool,
  List<Widget> children, {
  Color? accent,
}) => showAppSheet<void>(
  context,
  title: tool.label,
  icon: tool.icon,
  iconColor: accent ?? tool.accent,
  builder: (_, _) => children,
);

class OptionGroup extends StatelessWidget {
  const OptionGroup(this.title, {super.key, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.group),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.hair),
          child: Semantics(
            header: true,
            child: Text(title, style: AppText.bodyStrong),
          ),
        ),
        ...children,
      ],
    ),
  );
}

class InfoText extends StatelessWidget {
  const InfoText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.tile),
    child: Text(text, style: AppText.bodyMuted),
  );
}

class InfoTable extends StatelessWidget {
  const InfoTable(this.rows, {super.key});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.tile),
    child: Column(
      children: [
        for (final (name, value) in rows)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(name, style: AppText.bodyMuted)),
                  const SizedBox(width: AppSpace.item),
                  Expanded(
                    child: Text(
                      value,
                      style: AppText.body,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Red keeps the eyes used to the dark while the red light is on.
class NightFilter extends StatelessWidget {
  const NightFilter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColorFiltered(
    // The brightness of each pixel, drawn in the red of AppColors.redText.
    colorFilter: const ColorFilter.matrix([
      .213, .715, .072, 0, 0, //
      .102, .342, .034, 0, 0, //
      .089, .300, .030, 0, 0, //
      0, 0, 0, 1, 0, //
    ]),
    child: child,
  );
}
