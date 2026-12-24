import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/light_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kit/kit.dart';

Future<void> showSosDialog(BuildContext context) =>
    showAppLayer<void>(context, builder: (_) => const _SosDialog());

class _SosDialog extends StatefulWidget {
  const _SosDialog();

  @override
  State<_SosDialog> createState() => _SosDialogState();
}

class _SosDialogState extends State<_SosDialog> {
  static const _longest = 20;
  final _text = TextEditingController(text: LightController().sosMessage);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _save() {
    LightController().setSosMessage(_text.text);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = _text.text;
    final empty = text.trim().isEmpty;
    final wrong = !empty && RegExp('[^A-Z0-9 ]').hasMatch(text);
    final ready = !empty && !wrong;
    return AppSheet(
      title: 'SOS message',
      buttons: ButtonRow([
        AppButton(
          'Cancel',
          kind: AppButtonKind.plain,
          onPressed: () => Navigator.pop(context),
        ),
        AppButton('Save', onPressed: ready ? _save : null),
      ]),
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                label: 'Message',
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    _UpperCase(),
                    LengthLimitingTextInputFormatter(_longest),
                  ],
                  // Keeps the field when the text cannot be saved.
                  onEditingComplete: ready ? _save : () {},
                  style: AppText.value,
                  decoration: fieldDecoration(context, bad: wrong),
                ),
              ),
            ),
            if (text != 'SOS') ...[
              const SizedBox(width: AppSpace.group),
              QuietLink(
                'Reset',
                semanticLabel: 'Reset message to SOS',
                onPressed: () {
                  _text.text = 'SOS';
                  _focus.requestFocus();
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.tight),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FieldNote(
                wrong
                    ? 'Only A to Z, 0 to 9 and spaces'
                    : empty
                    ? 'Type a message'
                    : '',
                bad: wrong,
              ),
            ),
            const SizedBox(width: AppSpace.item),
            Text('${text.length} of $_longest', style: AppText.label),
          ],
        ),
      ],
    );
  }
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
