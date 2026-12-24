import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/kit/kit.dart';
import 'concert_settings.dart';

Future<void> showTemplates(BuildContext context, ConcertSettings settings) =>
    showAppLayer<void>(
      context,
      builder: (context) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) => AppSheet(
          title: 'Templates',
          children: [
            for (final template in [
              ...settings.favorites,
              ...MessageTemplate.all.where((t) => !settings.isFavorite(t)),
            ])
              _TemplateRow(settings, template, key: ValueKey(template.text)),
          ],
        ),
      ),
    );

class _TemplateRow extends StatelessWidget {
  const _TemplateRow(this.settings, this.template, {super.key});

  final ConcertSettings settings;
  final MessageTemplate template;

  @override
  Widget build(BuildContext context) {
    final favorite = settings.isFavorite(template);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListRow(
              label: template.text,
              height: AppSize.button,
              lineAbove: false,
              onTap: () {
                settings.apply(template);
                Navigator.pop(context);
              },
            ),
          ),
          const SizedBox(width: AppSpace.group),
          RoundIconButton(
            favorite ? Icons.star : Icons.star_border,
            label: 'Favourite ${template.text}',
            color: favorite ? AppColors.text : AppColors.control,
            selected: favorite,
            onPressed: () => settings.toggleFavorite(template),
          ),
        ],
      ),
    );
  }
}
