import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/history.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'note.dart';
import 'tool_parts.dart';

class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key});

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen> {
  SensorViewModel? _model;
  int _lastSample = 0;
  final _follower = NoteFollower();
  final _trace = History();

  /// Stays true while a new request runs, so the gate does not blink.
  bool _isOff = false;
  bool _hasReading = false, _isAsking = false;

  final _tick = ValueNotifier(0);

  static const _info = [
    InfoText(
      'Play one note at a time, near the phone. 100 cents is the step from one '
      'note to the next. Within 5 cents counts as in tune.',
    ),
    InfoText(
      'This is a guide, tuned to A4 = 440 Hz. Noise and very low notes can '
      'mislead it.',
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_model != null) return;
    _model = context.read<SensorViewModel>();
    _model!.addListener(_record);
    _record();
  }

  void _record() {
    final model = _model!;
    final available = model.isSensorAvailable('sound');
    final asking = model.isRequestingSound;
    final off = !available && (_isOff || !asking);
    if (available != _hasReading || asking != _isAsking || off != _isOff) {
      setState(() {
        _hasReading = available;
        _isAsking = asking;
        _isOff = off;
      });
    }
    final version = model.sampleVersion('pitch');
    if (!available || version == _lastSample) return;
    _lastSample = version;
    // The line breaks where the note changes: the scale is then another one.
    if (_follower.add(model.pitchFrequency)) _trace.add(History.none);
    _trace.add(_follower.note?.cents ?? History.none);
    _tick.value++;
  }

  @override
  void dispose() {
    _model?.removeListener(_record);
    _tick.dispose();
    super.dispose();
  }

  Widget _live(Widget Function() builder) =>
      ListenableBuilder(listenable: _tick, builder: (_, _) => builder());

  Widget _gauge() => GaugeOverStrip(
    part: .32,
    least: 48,
    most: 170,
    gap: 10,
    gauge: Gauge(
      colors: Tool.tuner.panelColors,
      min: -50,
      max: 50,
      zero: 0,
      value: _hasReading ? _follower.note?.cents : null,
      small: 5,
      ticks: const [
        (-50, '−50'), (-25, '−25'), (0, '0'), (25, '+25'), (50, '+50'), //
      ],
      good: const (-5, 5),
      lit: false,
      every: _model!.updateEvery,
    ),
    strip: TunerTrail(_trace),
  );

  Widget _answer(BuildContext context) {
    if (!_hasReading) return const ToolAnswer.updating(widest: 'A');
    final note = _follower.note;
    if (note == null) {
      return ToolAnswer.of(
        // As high as a note, so nothing moves.
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppLayout.of(context).answer),
          child: Center(
            heightFactor: 1,
            child: TitleScale(
              child: Text(
                'No tone',
                style: AppText.title.copyWith(color: Tool.tuner.ground.muted),
              ),
            ),
          ),
        ),
        word: 'Play one note',
        tone: WordTone.quiet,
      );
    }
    final good = isInTune(note.cents);
    return ToolAnswer(
      value: note.name,
      widest: note.name,
      unit: '${note.octave}',
      word: good
          ? 'In tune'
          : note.cents < 0
          ? 'Too low'
          : 'Too high',
      tone: good ? WordTone.plain : WordTone.strong,
      detail: formatCents(note.cents),
      good: good,
    );
  }

  @override
  Widget build(BuildContext context) => MicrophoneGate(
    tool: Tool.tuner,
    info: _info,
    model: _model!,
    off: _isOff,
    available: _hasReading,
    child: ToolScaffold(
      tool: Tool.tuner,
      info: _info,
      answer: _live(() => _answer(context)),
      panel: _live(_gauge),
      facts: _live(() {
        final note = _follower.note;
        String hertz(double cents) =>
            '${formatNumber(note!.exact * math.pow(2, cents / 1200))} Hz';
        return Facts([
          ('Frequency', note == null ? '–' : hertz(note.cents)),
          ('In tune at', note == null ? '–' : hertz(0)),
        ]);
      }),
    ),
  );
}

class TunerTrail extends StatelessWidget {
  const TunerTrail(this.trace, {super.key});

  /// In cents, [History.none] without a tone.
  final History trace;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TrailPainter(
      trace,
      AppLayout.of(context).edge,
      AppFont.of(context),
      MediaQuery.textScalerOf(context),
    ),
    size: Size.infinite,
  );
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.trace, this.edge, this.font, this.scaler)
    : _newest = trace.samples.lastOrNull;

  final History trace;
  final double edge;
  final TextStyle font;
  final TextScaler scaler;

  /// The trace changes in place; a new last reading says that it did.
  final ({DateTime time, double value})? _newest;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = Tool.tuner.panelColors;
    TextPainter text(String words) =>
        paintedText(words, colors.text, font: font, scaler: scaler);
    final old = text('10 s ago'), now = text('Now');
    const top = 10.0;
    final bottom = size.height - old.height - 6, middle = (top + bottom) / 2;
    double y(double cents) =>
        middle - ((bottom - top) / 2 - 4) * cents.clamp(-50, 50) / 50;

    final end = size.width - edge;
    final runs = traceOf(
      trace,
      width: end,
      y: y,
      window: const Duration(seconds: 10),
    );
    canvas.drawRect(
      Rect.fromLTRB(0, y(5), size.width, y(-5)),
      Paint()..color = AppColors.goodZone,
    );
    drawTrace(canvas, runs, colors.text);
    if (runs.isNotEmpty && !_newest!.value.isNaN) {
      canvas.drawCircle(runs.last.last, 5, Paint()..color = colors.text);
    }
    // On a ground, as the line may pass behind them.
    final high = text('Too high'), low = text('Too low');
    for (final (word, y) in [(high, top), (low, bottom - 2 - low.height)]) {
      canvas.drawRRect(
        RRect.fromRectXY((Offset(edge, y) & word.size).inflate(3), 4, 4),
        Paint()..color = colors.page,
      );
      word.paint(canvas, Offset(edge, y));
    }
    old.paint(canvas, Offset(edge, size.height - old.height));
    now.paint(canvas, Offset(end - now.width, size.height - now.height));
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old._newest != _newest || old.edge != edge || old.scaler != scaler;
}
