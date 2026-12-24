import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'pressable.dart';

/// [next] opens another screen, [more] opens in place.
enum RowEnd { none, next, more, check }

class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.icon,
    this.lead,
    this.note,
    this.labelColor,
    this.end = RowEnd.none,
    this.onTap,
    this.lineAbove = true,
    this.height = AppSize.touch,
    this.selected,
    this.expanded,
    this.child,
  });

  final String label;
  final String? value;

  /// In the place of [value], when only the value must rebuild.
  final Widget? valueWidget;
  final IconData? icon;

  /// In the place of [icon].
  final Widget? lead;
  final Widget? note;
  final Color? labelColor;
  final RowEnd end;
  final VoidCallback? onTap;
  final bool lineAbove;

  /// 56 for a link row, a row with a [note] or a choice in a sheet.
  final double height;

  /// Null when the row is not a choice.
  final bool? selected;

  /// Null when the row does not open in place.
  final bool? expanded;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ground = Ground.around(context);
    final value =
        valueWidget ??
        (this.value == null
            ? null
            : Text(this.value!, maxLines: 1, overflow: TextOverflow.ellipsis));
    final quiet = value == null
        ? null
        : DefaultTextStyle.merge(
            style: AppText.body.copyWith(color: ground.muted),
            textAlign: TextAlign.end,
            child: value,
          );
    final large = hasLargeText(context);
    final open = expanded ?? false;
    final note = this.note;
    final name = Text(label, style: AppText.body.copyWith(color: labelColor));
    final words = note == null
        ? name
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [name, note],
          );
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: lineAbove ? height - 1 : height),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: large ? AppSpace.tight : 0),
        child: Row(
          children: [
            if (lead != null) ...[
              lead!,
              const SizedBox(width: AppSpace.tile),
            ] else if (icon != null) ...[
              Icon(icon, size: AppSize.iconList, color: ground.muted),
              const SizedBox(width: AppSpace.tight),
            ],
            if (large && quiet != null)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [words, quiet],
                ),
              )
            else if (quiet != null)
              // The value drops under a name that is too long to share the line.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpace.item,
                  children: [words, quiet],
                ),
              )
            else
              Expanded(child: words),
            if (end == RowEnd.none && lead != null && onTap == null)
              // Keeps values in one column with the rows that have a sign.
              const SizedBox(width: AppSpace.tight + AppSize.iconList),
            if (end != RowEnd.none) ...[
              const SizedBox(width: AppSpace.tight),
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: AppMotion.less(context)
                    ? Duration.zero
                    : open
                    ? AppMotion.time
                    : AppMotion.small,
                curve: AppMotion.curve,
                child: Icon(
                  switch (end) {
                    RowEnd.next => Icons.chevron_right,
                    RowEnd.check => Icons.check,
                    _ => Icons.expand_more,
                  },
                  size: end == RowEnd.check ? AppSize.icon : AppSize.iconList,
                  color: end == RowEnd.check ? AppColors.text : ground.control,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lineAbove)
          ColoredBox(
            color: ground.line,
            child: const SizedBox(height: 1, width: double.infinity),
          ),
        MergeSemantics(
          child: onTap == null
              ? row
              : Semantics(
                  button: true,
                  selected: selected,
                  expanded: expanded,
                  child: Pressable(
                    onTap: onTap,
                    radius: AppSpace.tile,
                    bleed: AppSpace.tile,
                    autofocus: selected ?? false,
                    child: row,
                  ),
                ),
        ),
        if (expanded != null) _Reveal(open: open, child: child),
      ],
    );
  }
}

class _Reveal extends StatefulWidget {
  const _Reveal({required this.open, required this.child});

  final bool open;
  final Widget? child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.time,
    reverseDuration: AppMotion.small,
    value: widget.open ? 1 : 0,
  )..addStatusListener((_) => setState(() {}));
  late final _curve = _controller.drive(CurveTween(curve: AppMotion.curve));
  Widget? _last;

  @override
  void initState() {
    super.initState();
    _controller;
  }

  @override
  void didUpdateWidget(_Reveal old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    final less = AppMotion.less(context);
    _controller
      ..duration = less ? AppMotion.fade : AppMotion.time
      ..reverseDuration = less ? AppMotion.fade : AppMotion.small;
    widget.open ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The caller may leave the child out as soon as the row is closed.
    if (widget.child != null) _last = widget.child;
    if (_controller.isDismissed) return const SizedBox.shrink();
    final child = SizedBox(width: double.infinity, child: _last);
    return AppMotion.less(context)
        ? FadeTransition(opacity: _curve, child: child)
        : SizeTransition(
            sizeFactor: _curve,
            alignment: Alignment.topCenter,
            child: child,
          );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppText.value.copyWith(fontWeight: FontWeight.w500),
    ),
  );
}

class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.tight),
    child: Semantics(header: true, child: Text(text, style: AppText.label)),
  );
}
