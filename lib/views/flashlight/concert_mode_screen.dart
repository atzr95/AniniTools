import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/text_style_config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kit/kit.dart';
import 'concert/concert_settings.dart';
import 'concert/concert_show.dart';
import 'concert/options_sheet.dart';
import 'concert/sign.dart';
import 'concert/templates_sheet.dart';

export 'concert/concert_settings.dart' show MessageTemplate;

class ConcertModeScreen extends StatefulWidget {
  const ConcertModeScreen({super.key});

  @override
  State<ConcertModeScreen> createState() => _ConcertModeScreenState();
}

class _ConcertModeScreenState extends State<ConcertModeScreen> {
  late final ConcertSettings _settings = ConcertSettings(
    onSaveFailed: () async =>
        mounted &&
        await showAppQuestion(
          context,
          title: 'Could not save changes',
          text: 'Your last changes are lost when you leave Concert mode.',
          action: 'Try again',
          problem: true,
          accent: _settings.accent,
        ),
  );
  late final _message = TextEditingController(text: _settings.message);
  final _preview = GlobalKey();

  /// The preview scrolls only while you set the scroll.
  bool _optionsOpen = false;

  @override
  void initState() {
    super.initState();
    _settings
      ..addListener(_changed)
      ..load();
  }

  @override
  void dispose() {
    _settings.dispose();
    _message.dispose();
    super.dispose();
  }

  void _changed() {
    if (_message.text != _settings.message) _message.text = _settings.message;
    setState(() {});
  }

  void _pickColor(Color color) => _settings.change(() {
    _settings.solidColor = color;
    _settings.colorMode = ColorMode.solid;
  });

  Future<void> _openOptions() async {
    final box = _preview.currentContext!.findRenderObject()! as RenderBox;
    final under = box.localToGlobal(Offset(0, box.size.height)).dy;
    setState(() => _optionsOpen = true);
    await showConcertOptions(
      context,
      _settings,
      top: hasLargeText(context)
          ? 0
          : math.min(
              under + AppSpace.tile,
              MediaQuery.sizeOf(context).height * .45,
            ),
    );
    if (mounted) setState(() => _optionsOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final row = layout.short ? AppSize.touch : AppSize.button;
    final lost = _settings.lostCharacters;
    return ToolPage(
      tool: Tool.concert,
      accent: _settings.accent,
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
            child: ClipRRect(
              key: _preview,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Sign(
                      _settings,
                      preview: true,
                      scrolls: _optionsOpen && !AppMotion.less(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: layout.short ? 0 : AppSpace.tight),
        // Its own context, so the line takes the colour of the sign.
        Builder(
          builder: (context) => Semantics(
            label: 'Message',
            child: TextField(
              controller: _message,
              style: AppText.value,
              cursorColor: Theme.of(context).colorScheme.primary,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
              decoration: fieldDecoration(context).copyWith(
                hintText: 'Message',
                hintStyle: AppText.value.copyWith(color: AppColors.textMuted),
                contentPadding: EdgeInsets.symmetric(
                  vertical: (row - AppSpace.group) / 2,
                ),
              ),
              onChanged: (text) =>
                  _settings.change(() => _settings.message = text),
            ),
          ),
        ),
        if (lost.isNotEmpty)
          FieldNote(
            'Not in this style: ${lost.take(8).join(' ')}'
            '${lost.length > 8 ? ' …' : ''}',
          ),
        SizedBox(height: layout.short ? AppSpace.tight : AppSpace.item),
        SegmentedBar(
          columns: layout.wide ? 6 : 3,
          segments: const [
            Segment(TextDisplayStyle.normal, 'Normal'),
            Segment(TextDisplayStyle.ledMatrix, 'LED'),
            Segment(TextDisplayStyle.neon, 'Neon'),
            Segment(TextDisplayStyle.sevenSegment, '7-segment'),
            Segment(TextDisplayStyle.pixel, 'Pixel'),
            Segment(TextDisplayStyle.stadium, 'Bulb'),
          ],
          selected: _settings.textStyle,
          onChanged: (style) =>
              _settings.change(() => _settings.textStyle = style),
        ),
        SizedBox(height: layout.short ? 0 : AppSpace.tight),
        ColorSwatches(
          columns: layout.wide ? 9 : 5,
          colors: AppColors.sign,
          selected: _settings.colorMode == ColorMode.solid
              ? _settings.solidColor
              : null,
          onChanged: _pickColor,
          onOwn: () => showColorSheet(
            context,
            color: _settings.solidColor,
            onChanged: _pickColor,
          ),
        ),
        SizedBox(height: layout.short ? AppSpace.tight : AppSpace.item),
        ListRow(
          label: 'Templates',
          end: RowEnd.next,
          height: row,
          onTap: () => showTemplates(context, _settings),
        ),
        ListRow(
          label: 'Motion and size',
          end: RowEnd.next,
          height: row,
          onTap: _openOptions,
        ),
        SizedBox(height: layout.wide ? AppSpace.group : AppSpace.item),
        AppButton(
          'Start',
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.push(context, ConcertShow.route(context, _settings));
          },
        ),
      ],
    );
  }
}
