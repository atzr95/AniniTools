import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/opening.dart';
import 'buttons.dart';
import 'light_switch.dart';
import 'sheet.dart';

/// One child may be [Expanded] or [Flexible]. For [IntrinsicHeight] it needs a
/// smallest height and no LayoutBuilder in it.
class ToolPage extends StatelessWidget {
  const ToolPage({
    super.key,
    required this.tool,
    required this.children,
    this.info,
    this.accent,
    this.mainAxisAlignment = MainAxisAlignment.start,
  });

  final Tool tool;
  final List<Widget> children;

  /// Null for no info button.
  final List<Widget>? info;

  /// For a tool that changes its colour, as the sign of Concert mode does.
  final Color? accent;
  final MainAxisAlignment mainAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    return Theme(
      data: appTheme(accent ?? tool.active, tool.ground),
      child: Scaffold(
        // Outside the scroll view, so nothing scrolls behind the clock.
        body: Padding(
          padding: EdgeInsets.only(top: layout.top),
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: box.maxHeight,
                    maxWidth: AppSize.pageMax,
                  ),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: layout.bottom + AppSpace.tight,
                      ),
                      child: Column(
                        children: [
                          Padding(
                            // The icons stand on the edge, touch areas pass it.
                            padding: EdgeInsets.symmetric(
                              horizontal: layout.edge - AppSpace.tile,
                            ),
                            child: _ToolBar(
                              tool: tool,
                              info: info,
                              accent: accent ?? tool.accent,
                              onColour: tool.ground != Ground.dark,
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: layout.edge,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisAlignment: mainAxisAlignment,
                                children: children,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EdgeToEdge extends StatelessWidget {
  const _EdgeToEdge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final width = layout.content + 2 * layout.edge;
    return OverflowBox(minWidth: width, maxWidth: width, child: child);
  }
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({
    required this.tool,
    required this.info,
    required this.accent,
    required this.onColour,
  });

  final bool onColour;
  final Tool tool;
  final List<Widget>? info;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final info = this.info;
    final large = hasLargeText(context);
    final title = Semantics(
      header: true,
      child: Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: Travel(
          from: (place) => place.name,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tool.icon,
                size: AppSize.iconList,
                color: onColour ? AppColors.text : accent,
              ),
              const SizedBox(width: AppSpace.tight),
              Flexible(child: Text(tool.label, style: AppText.bodyStrong)),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        SizedBox(
          height: AppSize.button,
          child: Row(
            children: [
              Rise(
                child: RoundIconButton(
                  Icons.arrow_back,
                  label: 'Back',
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              const SizedBox(width: AppSpace.tight),
              Expanded(child: large ? const SizedBox() : title),
              const SizedBox(width: AppSpace.tight),
              if (info != null) ...[
                Rise(
                  child: RoundIconButton(
                    Icons.info_outline,
                    label: 'About ${tool.label}',
                    onPressed: () =>
                        showToolInfo(context, tool, info, accent: accent),
                  ),
                ),
                const SizedBox(width: AppSpace.group),
              ],
              const Rise(child: LightButton()),
            ],
          ),
        ),
        if (large)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.tile),
            child: title,
          ),
      ],
    );
  }
}

/// For live values wrap the part that changes, not the whole scaffold.
class ToolScaffold extends StatelessWidget {
  const ToolScaffold({
    super.key,
    required this.tool,
    required this.info,
    required this.answer,
    required this.panel,
    this.round = false,
    this.caption,
    this.facts,
    this.controls = const [],
    this.actions = const [],
    this.why,
  });

  final Tool tool;
  final List<Widget> info;

  /// A [ToolAnswer].
  final Widget answer;

  /// Gets the page width without margins, and all height left, at least 176.
  final Widget panel;

  /// For a round dial, which may be higher on a tablet than a gauge or a chart.
  final bool round;
  final Widget? caption;

  /// A [Facts].
  final Widget? facts;

  /// Not shown without [actions].
  final List<Widget> controls;

  /// At most two buttons, Reset first.
  final List<Widget> actions;
  final String? why;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final gap = layout.short ? AppSpace.tight : AppSpace.item;
    final facts = this.facts, caption = this.caption;
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controls.isNotEmpty) ...[
          if (!layout.wide) SizedBox(height: gap),
          ...controls,
        ],
        if (!layout.wide || controls.isNotEmpty)
          SizedBox(height: layout.short ? AppSpace.item : AppSpace.group),
        ButtonRow(actions, why: why),
      ],
    );
    return ToolPage(
      tool: tool,
      info: info,
      mainAxisAlignment: layout.wide
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        answer,
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // Large words beside a chart need the height.
              minHeight: hasLargeText(context)
                  ? 320
                  : layout.short
                  ? 176
                  : 200,
              // A chart that is too high makes a small change look steep.
              maxHeight: !layout.wide
                  ? double.infinity
                  : round
                  ? 756
                  : layout.content * .75,
            ),
            child: SizedBox.expand(
              child: _EdgeToEdge(
                child: Travel(from: (place) => place.picture, child: panel),
              ),
            ),
          ),
        ),
        if (caption != null)
          Rise(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSize.columnMax),
                child: caption,
              ),
            ),
          ),
        if (layout.wide)
          Rise(
            step: 1,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.section),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: facts ?? const SizedBox()),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.major),
                    Expanded(child: side),
                  ],
                ],
              ),
            ),
          )
        else ...[
          if (facts != null) ...[
            SizedBox(height: gap),
            Rise(step: 1, child: facts),
          ],
          if (actions.isNotEmpty) Rise(step: 2, child: side),
        ],
      ],
    );
  }
}

/// Strong for a level such as "Weak", quiet while there is no reading.
enum WordTone { plain, strong, quiet }

class ToolAnswer extends StatelessWidget {
  const ToolAnswer({
    super.key,
    required this.value,
    required this.widest,
    this.unit,
    this.word = '',
    this.tone = WordTone.plain,
    this.detail,
    this.good = false,
    this.smallWord = false,
  }) : number = null;

  const ToolAnswer.updating({super.key, required this.widest, this.unit})
    : value = '–',
      word = 'Updating',
      tone = WordTone.quiet,
      detail = null,
      good = false,
      smallWord = false,
      number = null;

  const ToolAnswer.of(
    Widget this.number, {
    super.key,
    this.word = '',
    this.tone = WordTone.plain,
    this.detail,
    this.good = false,
  }) : value = '',
       widest = '',
       unit = null,
       smallWord = false;

  final String value;

  /// The widest value it can show, such as "88.8", so the unit never moves.
  final String widest;
  final String? unit;
  final String word;
  final WordTone tone;
  final String? detail;
  final bool good;

  /// For a [word] that is a line of text. The number then stays white.
  final bool smallWord;
  final Widget? number;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: good ? 1 : 0),
    // It turns green together with its instrument, and back at once.
    duration: good && !AppMotion.less(context)
        ? AppMotion.small
        : Duration.zero,
    builder: (context, green, _) => _build(context, green),
  );

  Widget _build(BuildContext context, double green) {
    final layout = AppLayout.of(context);
    final large = hasLargeText(context);
    final ground = Ground.around(context);
    final style = AppText.answer(context).copyWith(
      color: Color.lerp(AppColors.text, ground.good, smallWord ? 0 : green),
    );
    final unitStyle = AppText.value.copyWith(color: ground.muted);
    final degree = unit == '°';
    final number = Stack(
      alignment: value == '–'
          ? Alignment.center
          : AlignmentDirectional.centerEnd,
      children: [
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Text(widest, style: style, softWrap: false),
        ),
        Travel(
          from: (place) => place.value,
          child: Text(value, style: style, softWrap: false),
        ),
      ],
    );
    final unitText = unit == null || (degree && value == '–')
        ? null
        : Text(unit!, style: degree ? style : unitStyle, softWrap: false);
    return MergeSemantics(
      child: Padding(
        padding: layout.wide
            ? const EdgeInsets.only(
                top: AppSpace.group,
                bottom: AppSpace.section,
              )
            : layout.short
            ? const EdgeInsets.only(bottom: AppSpace.tight)
            : const EdgeInsets.only(top: AppSpace.tight, bottom: AppSpace.item),
        child: Column(
          children: [
            if (this.number != null)
              this.number!
            else if (large) ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [number, if (degree) ?unitText]),
              ),
              if (!degree) ?unitText,
            ] else
              // Number and unit get smaller together before one of them is cut.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    number,
                    if (unitText != null) ...[
                      if (!degree) const SizedBox(width: AppSpace.tight),
                      Rise(child: unitText),
                    ],
                  ],
                ),
              ),
            SizedBox(height: layout.short ? 0 : AppSpace.tight),
            Rise(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (good)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: AppSpace.hair),
                          child: Icon(
                            Icons.check,
                            size: AppSize.iconList,
                            color: ground.good,
                          ),
                        ),
                      ),
                    TextSpan(text: word),
                    if (detail != null)
                      TextSpan(
                        text: word.isEmpty ? detail : ' $detail',
                        style: TextStyle(
                          color: ground.muted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
                style:
                    (switch ((smallWord, layout.wide)) {
                      (true, false) => AppText.body,
                      (false, true) => AppText.title,
                      _ => AppText.value,
                    }).copyWith(
                      color: Color.lerp(
                        tone == WordTone.quiet ? ground.muted : AppColors.text,
                        ground.good,
                        green,
                      ),
                      fontWeight: tone == WordTone.strong
                          ? FontWeight.w500
                          : null,
                    ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// At most three: they share one line.
class Facts extends StatelessWidget {
  const Facts(this.facts, {super.key, this.big = false});

  final List<(String name, String value)> facts;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final wide = AppLayout.of(context).wide;
    final items = [
      for (final (name, value) in facts)
        MergeSemantics(
          child: Column(
            children: [
              Text(
                name,
                style: AppText.label.copyWith(
                  color: Ground.around(context).muted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.hair),
              Text(
                value,
                style: big
                    ? AppText.title
                    // Three coordinates side by side need the smaller one.
                    : wide && facts.length < 3
                    ? AppText.value
                    : AppText.body,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
    ];
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.item),
            item,
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final item in items) Expanded(child: item)],
    );
  }
}

/// Keeps its height when [text] is empty.
class ToolCaption extends StatelessWidget {
  const ToolCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.tight),
    child: Text(
      text,
      style: AppText.label.copyWith(color: Ground.around(context).muted),
      textAlign: TextAlign.center,
    ),
  );
}
