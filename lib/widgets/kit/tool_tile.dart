import 'package:flutter/material.dart';

import '../../services/review_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/opening.dart';
import 'pressable.dart';

/// [context] is the tile or row that the tool grows out of.
Future<void> openTool(BuildContext context, Tool tool) async {
  await Navigator.pushNamed(context, tool.route, arguments: _placeOf(context));
  await ReviewService.maybeRequestReview();
}

TilePlace? _placeOf(BuildContext context) {
  Rect? rectOf(RenderObject? object) => object is RenderBox && object.hasSize
      ? object.localToGlobal(Offset.zero) & object.size
      : null;
  final tile = rectOf(context.findRenderObject());
  if (tile == null) return null;
  Rect? name, value, picture;
  void look(Element element) {
    final widget = element.widget;
    if (widget is ToolName) {
      name ??= rectOf(element.renderObject);
    } else if (widget is TileValue) {
      value ??= rectOf(element.renderObject);
    } else if (widget is CustomPaint) {
      picture ??= rectOf(element.renderObject);
    } else {
      element.visitChildren(look);
    }
  }

  (context as Element).visitChildren(look);
  return TilePlace(tile, name: name, value: value, picture: picture);
}

/// [picture] lies behind the words of the whole tile, and hides when large text
/// would touch it.
class ToolTile extends StatelessWidget {
  const ToolTile(
    this.tool, {
    super.key,
    required this.children,
    required this.minHeight,
    this.picture,
    this.childrenAtBottom = false,
  });

  final Tool tool;
  final List<Widget> children;
  final double minHeight;
  final Widget? picture;
  final bool childrenAtBottom;

  @override
  Widget build(BuildContext context) => ToolTileFrame(
    tool: tool,
    minHeight: minHeight,
    picture: picture,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpace.tile,
        vertical: AppLayout.of(context).short ? AppSpace.tight : AppSpace.tile,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: childrenAtBottom
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.hair),
            child: ToolName(tool, color: tool.tileColors.ink),
          ),
          if (childrenAtBottom)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            )
          else
            ...children,
        ],
      ),
    ),
  );
}

/// For a tile with its own layout.
class ToolTileFrame extends StatelessWidget {
  const ToolTileFrame({
    super.key,
    required this.tool,
    required this.minHeight,
    required this.child,
    this.picture,
  });

  final Tool tool;
  final double minHeight;
  final Widget child;
  final Widget? picture;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Pressable(
        onTap: () => openTool(context, tool),
        ground: tool.fill,
        pressed: tool.pressedFill,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
            minWidth: double.infinity,
          ),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (picture != null && !hasLargeText(context))
                Positioned.fill(child: ExcludeSemantics(child: picture)),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class ToolName extends StatelessWidget {
  const ToolName(this.tool, {super.key, required this.color});

  final Tool tool;

  /// Of the icon.
  final Color color;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppSize.iconList),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(tool.icon, size: AppSize.iconList, color: color),
        const SizedBox(width: AppSpace.tight),
        Flexible(
          child: Text(
            tool.label,
            style: AppText.label.copyWith(
              color: AppColors.onFill,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class TileValue extends StatelessWidget {
  const TileValue(this.value, {super.key, this.unit});

  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: value,
      children: [
        if (unit != null) TextSpan(text: ' $unit', style: _quietOnFill),
      ],
    ),
    style: AppText.value.copyWith(color: AppColors.onFill),
  );
}

class TileLabel extends StatelessWidget {
  const TileLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: _quietOnFill);
}

final _quietOnFill = AppText.label.copyWith(
  color: AppColors.onFill.withValues(alpha: .92),
);

/// Off: the person has not allowed the sensor. The tool behind the tile asks.
class TileStatus extends StatelessWidget {
  const TileStatus.off(this.icon, {super.key}) : text = 'Tap to turn on';
  const TileStatus.updating({super.key}) : icon = Icons.sync, text = 'Updating';

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: AppSize.iconList, color: AppColors.onFill),
      const SizedBox(width: AppSpace.tight),
      Flexible(
        child: Text(
          text,
          style: AppText.body.copyWith(color: AppColors.onFill),
        ),
      ),
    ],
  );
}
