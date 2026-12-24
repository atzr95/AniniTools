import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/reporting_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/kit/kit.dart';

Future<void> showAboutSheet(
  BuildContext context,
  ReportingPreferences reporting,
) => showAppLayer<void>(
  context,
  accent: AppColors.light,
  builder: (_) => AboutSheet(reporting: reporting),
);

enum _Page { about, shared, policy }

class AboutSheet extends StatefulWidget {
  const AboutSheet({super.key, required this.reporting});

  final ReportingPreferences reporting;

  @override
  State<AboutSheet> createState() => _AboutSheetState();
}

class _AboutSheetState extends State<AboutSheet> {
  _Page _page = _Page.about;
  bool _saving = false, _failed = false;
  String _language = 'en';
  Future<String>? _policy;
  String? _version;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  /// From the bundled pubspec.yaml, so it is always the version of this build.
  Future<void> _loadVersion() async {
    try {
      final version = RegExp(
        r'^version:\s*([\d.]+)',
        multiLine: true,
      ).firstMatch(await rootBundle.loadString('pubspec.yaml'))?.group(1);
      if (mounted) setState(() => _version = version);
    } catch (_) {
      // No row.
    }
  }

  Future<void> _changeChoice(bool enabled) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.reporting.setEnabled(enabled);
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _loadPolicy([String? language]) => setState(() {
    _page = _Page.policy;
    _language = language ?? _language;
    _policy = rootBundle.loadString('assets/privacy/$_language.txt');
  });

  void _back() => setState(() => _page = _Page.about);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _page == _Page.about,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: switch (_page) {
      _Page.about => _aboutSheet(),
      _Page.shared => _sharedSheet(),
      _Page.policy => _policySheet(),
    },
  );

  Widget _aboutSheet() => ListenableBuilder(
    listenable: widget.reporting,
    builder: (context, _) => AppSheet(
      key: const ValueKey(_Page.about),
      title: 'AniniTools',
      children: [
        const GroupTitle('Privacy & data'),
        SwitchRow(
          label: 'Share optional app reports',
          value: widget.reporting.enabled,
          onChanged: _saving ? null : _changeChoice,
          note: _saving
              ? 'Saving your choice'
              : _failed
              ? 'Could not change this. Try again.'
              : 'Helps us find faults. All tools work without it.',
          bad: _failed && !_saving,
        ),
        const SizedBox(height: AppSpace.item),
        ListRow(
          label: 'What is shared',
          end: RowEnd.next,
          height: AppSize.button,
          onTap: () => setState(() => _page = _Page.shared),
        ),
        ListRow(
          label: 'Privacy policy',
          end: RowEnd.next,
          height: AppSize.button,
          onTap: _loadPolicy,
        ),
        const ListRow(
          label: 'Support',
          valueWidget: SelectableText('aniniwtf@gmail.com'),
          height: AppSize.button,
        ),
        if (_version != null)
          ListRow(label: 'Version', value: _version, height: AppSize.button),
      ],
    ),
  );

  Widget _done() => AppButton(
    'Done',
    kind: AppButtonKind.plain,
    onPressed: () => Navigator.pop(context),
  );

  Widget _sharedSheet() => AppSheet(
    key: const ValueKey(_Page.shared),
    title: 'What is shared',
    onBack: _back,
    buttons: _done(),
    children: const [
      InfoText(
        'If on, Google receives screen use, app and device IDs, '
        'device details, approximate location from your internet '
        'address, and crash reports. We use these to understand '
        'use and fix faults. This does not send your microphone '
        'audio, GPS coordinates, messages or favorites.',
      ),
      InfoText(
        'Turn this off here at any time to stop future reports. '
        'This does not erase reports already sent to Google.',
      ),
    ],
  );

  Widget _policySheet() => AppSheet(
    key: ValueKey('policy $_language'),
    title: 'Privacy policy',
    onBack: _back,
    buttons: _done(),
    children: [
      SegmentedBar(
        segments: const [
          Segment('en', 'English'),
          Segment('ms', 'Bahasa Malaysia'),
        ],
        selected: _language,
        onChanged: _loadPolicy,
        ground: AppColors.background,
      ),
      const SizedBox(height: AppSpace.item),
      FutureBuilder<String>(
        future: _policy,
        builder: (context, snapshot) => snapshot.hasError
            ? QuietLink(
                'Could not load the policy. Try again.',
                onPressed: _loadPolicy,
              )
            : SelectableText(snapshot.data ?? '', style: AppText.bodyMuted),
      ),
    ],
  );
}
