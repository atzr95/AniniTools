import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../viewmodels/sensor_viewmodel.dart';
import '../../widgets/kit/kit.dart';
import 'live.dart';
import 'location_actions.dart';

class SensorCheckScreen extends StatefulWidget {
  const SensorCheckScreen({super.key});

  @override
  State<SensorCheckScreen> createState() => _SensorCheckScreenState();
}

class _SensorCheckScreenState extends State<SensorCheckScreen> {
  String? _open;

  /// If one stays off after Enable, its row opens with the ways out: the phone
  /// may not ask a second time.
  final _asked = <String>{};

  static const _info = [
    InfoText(
      'Works means a reading came from the sensor. It does not mean the number '
      'is exact.',
    ),
    InfoText(
      'For Proximity, cover the top of the screen with your hand. If nothing '
      'changes, the phone may not have this sensor.',
    ),
    InfoText(
      'Total magnetic field is normally 25 to 65 µT. Acceleration is about 9.8 '
      'm/s² at rest, because it includes gravity.',
    ),
  ];

  Future<void> _enable(String sensor, Future<void> Function() start) async {
    setState(() => _asked.add(sensor));
    await start();
    if (!mounted) return;
    final model = context.read<SensorViewModel>();
    if (model.stateOf(sensor) == SensorState.off) {
      setState(() => _open = sensor);
    }
  }

  @override
  Widget build(BuildContext context) => ToolPage(
    tool: Tool.check,
    info: _info,
    children: [
      const _Count(),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSize.sheetMax),
          child: Column(
            children: [
              _battery(),
              _field(),
              _pitch(),
              _gps(),
              _acceleration(),
              _orientation(),
              _gyroscope(),
              _proximity(),
              _pressure(),
            ],
          ),
        ),
      ),
    ],
  );

  /// [word] and [value] are asked only with a reading, [more] also when [help]
  /// is true: no reading, but something the person can do.
  Widget _row(
    String sensor,
    String label,
    IconData Function(SensorViewModel model) icon, {
    Tool? tool,
    required String Function(SensorViewModel model) word,
    String Function(SensorViewModel model)? value,
    String Function(SensorViewModel model)? waiting,
    bool Function(SensorViewModel model)? isLow,
    bool Function(SensorViewModel model)? help,
    Future<void> Function(SensorViewModel model)? enable,
    List<Widget> Function(SensorViewModel model)? more,
  }) => Live(
    [
      sensor,
      // It tells if the phone stands still.
      if (sensor == 'accelerometer') 'linearAcceleration',
    ],
    (context, model) {
      final state = model.stateOf(sensor);
      final works = state == SensorState.works;
      final reading = works && model.isSensorAvailable(sensor);
      final helps = !reading && (help?.call(model) ?? false);
      final low = reading && (isLow?.call(model) ?? false);
      final ask = state == SensorState.off && !helps;
      final opens = more != null && (reading || helps);
      final open = opens && _open == sensor;
      return ListRow(
        key: ValueKey(sensor),
        label: label,
        labelColor: state == SensorState.missing ? AppColors.textMuted : null,
        lineAbove: sensor != checkedSensors.first,
        height: AppLayout.of(context).wide
            ? AppSize.chip + AppSpace.group
            : AppSize.button,
        lead: _Chip(
          icon(model),
          ground: works ? tool?.fill ?? AppColors.raised : null,
          color: state == SensorState.missing
              ? AppColors.textMuted
              : AppColors.onFill,
        ),
        note: _Note(
          switch (state) {
            _ when low => 'Low',
            _ when reading => word(model),
            // It gave a reading before, but not since the screen opened.
            SensorState.works => sensor == 'proximity' ? 'Tested' : 'Updating',
            SensorState.off => 'Off',
            SensorState.waiting => waiting?.call(model) ?? 'Updating',
            SensorState.missing => 'Not on this device',
          },
          icon: low
              ? Icons.battery_alert
              : works && !(sensor == 'gps' && model.isLocationOld)
              ? Icons.check
              : null,
          bad: low,
          strong: state == SensorState.waiting,
        ),
        valueWidget: ask
            ? Text('Enable', style: AppText.bodyStrong)
            : reading && value != null
            ? Text(value(model))
            : null,
        end: opens ? RowEnd.more : RowEnd.none,
        expanded: opens ? open : null,
        onTap: ask
            ? () => _enable(sensor, () => enable!(model))
            : opens
            ? () => setState(() => _open = open ? null : sensor)
            : null,
        child: open
            ? Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.item),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: more(model),
                ),
              )
            : null,
      );
    },
  );

  Widget _chart(
    SensorViewModel model,
    String history, {
    Tool? tool,
    int digits = 1,
    double? top,
  }) => _chartBox(
    HistoryChart.auto(
      history: model.history(history),
      colors: InstrumentColors.onPage(tool?.accent ?? AppColors.text),
      digits: digits,
      top: top,
    ),
  );

  Widget _chartBox(Widget chart) => Container(
    height: hasLargeText(context) ? 200 : 128,
    // A large number at the top line passes the chart.
    padding: EdgeInsets.only(top: hasLargeText(context) ? AppSpace.tight : 0),
    child: chart,
  );

  Widget _battery() => _row(
    'battery',
    'Battery',
    (model) =>
        model.isCharging ? Icons.battery_charging_full : Icons.battery_full,
    word: (model) => switch (model.batteryStatus) {
      'Charging' => 'Charging',
      'Full' => 'Full',
      'Discharging' || 'Not Charging' => 'Not charging',
      _ => 'Working',
    },
    isLow: (model) => model.batteryLevel <= 20 && !model.isCharging,
    value: (model) => '${model.batteryLevel} %',
  );

  Widget _field() => _row(
    'magnetic',
    'Total magnetic field',
    (_) => Tool.magnetic.icon,
    tool: Tool.magnetic,
    word: (model) => fieldWord(model.magneticField),
    value: (model) => '${formatNumber(model.magneticField)} µT',
    more: (model) => [_chart(model, 'magnetic', tool: Tool.magnetic)],
  );

  Widget _pitch() => _row(
    'sound',
    'Sound pitch',
    (_) => Tool.tuner.icon,
    tool: Tool.tuner,
    word: (model) => model.pitchFrequency > 0 ? 'Tone heard' : 'No tone',
    value: (model) => model.pitchFrequency > 0
        ? '${formatNumber(model.pitchFrequency)} Hz'
        : '–',
    waiting: (_) => 'Starting microphone',
    enable: (model) => model.retrySoundMonitoring(),
    help: (model) => model.isSoundOff && _asked.contains('sound'),
    more: (model) => model.isSensorAvailable('sound')
        ? [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.tight),
              child: Facts([
                ('Note', model.pitchFrequency > 0 ? model.pitchNote : '–'),
              ]),
            ),
            _chart(model, 'pitch', tool: Tool.tuner),
          ]
        : [
            Text(model.soundStatus, style: AppText.bodyMuted),
            const SizedBox(height: AppSpace.item),
            AppButton(
              'Enable microphone',
              kind: AppButtonKind.plain,
              onPressed: model.retrySoundMonitoring,
            ),
            const SizedBox(height: AppSpace.group),
            QuietLink('Open app settings', onPressed: model.openAppSettings),
          ],
  );

  Widget _gps() => _row(
    'gps',
    'GPS',
    (_) => Icons.gps_fixed,
    tool: Tool.location,
    word: (model) => model.isLocationOld ? 'Old reading' : model.accuracyWord,
    value: (model) =>
        model.gpsAccuracy == 0 ? '–' : '±${formatDistance(model.gpsAccuracy)}',
    waiting: (model) => model.isLoadingGPS
        ? 'Waiting for GPS'
        : model.gpsStatus.split('. ').first,
    enable: (model) => model.retryLocationPermission(),
    // Allowed, but no signal or location is off on the phone.
    help: (model) =>
        !model.isLoadingGPS &&
        (model.hasLocationPermission || _asked.contains('gps')),
    more: (model) {
      final on = model.isSensorAvailable('gps');
      return [
        if (on)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.tight),
            child: Facts([
              ('GPS altitude', formatHeight(model.altitude)),
              ('Latitude', formatLatitude(model.latitude)),
              ('Longitude', formatLongitude(model.longitude)),
            ]),
          ),
        if (!on || model.isLocationOld) ...[
          Text(
            model.isLocationServiceOff
                ? 'Location services are off'
                : model.gpsStatus,
            style: AppText.bodyMuted,
          ),
          const SizedBox(height: AppSpace.item),
          LocationActions(
            allowed: model.hasLocationPermission,
            serviceOff: model.isLocationServiceOff,
            busy: model.isLoadingGPS,
            onStart: model.retryLocationPermission,
            onAppSettings: model.openAppSettings,
            onLocationSettings: model.openLocationSettings,
          ),
        ],
      ];
    },
  );

  Widget _acceleration() => _row(
    'accelerometer',
    'Acceleration',
    (_) => Tool.acceleration.icon,
    tool: Tool.acceleration,
    word: (model) {
      // Without gravity: the total is not exactly 9.8 on every phone.
      final motion = model.isSensorAvailable('linearAcceleration')
          ? model.linearAccelMagnitude
          : (model.accelMagnitude - 9.8).abs();
      return motion < .5 ? 'Still' : 'Moving';
    },
    value: (model) => '${formatNumber(model.accelMagnitude, 2)} m/s²',
    more: (model) => [
      _axes(model.accelX, model.accelY, model.accelZ, 2),
      _chart(model, 'accelerometer', tool: Tool.acceleration, digits: 2),
      const ToolCaption('With gravity, so about 9.8 at rest'),
    ],
  );

  Widget _orientation() => _row(
    'orientation',
    'Orientation',
    (_) => Icons.screen_rotation,
    tool: Tool.level,
    word: (model) =>
        tiltOf(_degrees(model.pitch), _degrees(model.roll)) < levelTolerance
        ? 'Level'
        : 'Tilted',
    value: (model) =>
        '${formatNumber(_degrees(model.pitch))}°, '
        '${formatNumber(_degrees(model.roll))}°',
    more: (model) {
      final pitch = model.history('tiltPitch'),
          roll = model.history('tiltRoll');
      if (pitch.isEmpty) return const [];
      // At least 2 degrees high, or noise looks like movement.
      final middle =
          (math.max(pitch.max, roll.max) + math.min(pitch.min, roll.min)) / 2;
      final low = math.min(math.min(pitch.min, roll.min), middle - 1);
      final high = math.max(math.max(pitch.max, roll.max), middle + 1);
      final colors = InstrumentColors.onPage(Tool.level.accent);
      return [
        _chartBox(
          HistoryChart(
            lines: [
              ChartLine(pitch, label: 'Pitch'),
              ChartLine(roll, label: 'Roll', color: colors.tick),
            ],
            min: low,
            max: high,
            colors: colors,
            grid: [
              (low, '${formatNumber(low)}°'),
              (high, '${formatNumber(high)}°'),
            ],
          ),
        ),
      ];
    },
  );

  Widget _gyroscope() => _row(
    'gyroscope',
    'Gyroscope',
    (_) => Icons.rotate_right,
    word: (model) => model.gyroMagnitude < .1 ? 'Not turning' : 'Turning',
    value: (model) => '${formatNumber(model.gyroMagnitude, 3)} rad/s',
    more: (model) => [
      _axes(model.gyroX, model.gyroY, model.gyroZ, 3),
      _chart(model, 'gyroscope', digits: 1, top: 1),
    ],
  );

  /// Its plugin does not tell when a phone has none.
  Widget _proximity() => _row(
    'proximity',
    'Proximity',
    (_) => Icons.back_hand,
    waiting: (_) => 'Cover the top of the screen',
    word: (model) => model.isNear ? 'Near' : 'Far',
  );

  Widget _pressure() => _row(
    'pressure',
    'Pressure',
    (_) => Icons.compress,
    tool: Tool.altitude,
    word: (model) {
      final history = model.history('pressure');
      // The same limit as the trend in the Altitude calculator.
      return history.isEmpty || history.max - history.min < .5
          ? 'Steady'
          : 'Changing';
    },
    value: (model) => '${formatNumber(model.pressure)} hPa',
    more: (model) => [_chart(model, 'pressure', tool: Tool.altitude)],
  );

  Widget _axes(double x, double y, double z, int digits) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.tight, bottom: AppSpace.item),
    child: Facts([
      ('X', formatNumber(x, digits)),
      ('Y', formatNumber(y, digits)),
      ('Z', formatNumber(z, digits)),
    ]),
  );

  static double _degrees(double radians) => radians * 180 / math.pi;
}

/// The field of the Earth alone is about 25 to 65 µT, by place.
String fieldWord(double microtesla) => microtesla < 25
    ? 'Weaker than usual'
    : microtesla > 65
    ? 'Stronger than usual'
    : 'Normal';

class _Count extends StatelessWidget {
  const _Count();

  @override
  Widget build(BuildContext context) {
    final (worksOf, off, waiting, test, missing) = context.select(
      (SensorViewModel model) => (
        model.worksOf,
        model.countOf(SensorState.off),
        model.countOf(SensorState.waiting),
        model.stateOf('proximity') == SensorState.waiting ? 1 : 0,
        model.countOf(SensorState.missing),
      ),
    );
    final rest = [
      if (off > 0) '$off off',
      if (test > 0) '$test to test',
      if (waiting > test) '${waiting - test} waiting',
      if (missing > 0) '$missing not on this device',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.tight),
      child: ToolAnswer(
        value: worksOf,
        widest: worksOf,
        unit: 'work',
        word: rest.isEmpty ? 'Every sensor gave a reading' : rest.join(', '),
        tone: WordTone.quiet,
        good: rest.isEmpty,
        smallWord: true,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, {required this.ground, required this.color});

  final IconData icon;
  final Color? ground;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: AppSize.chip,
    height: AppSize.chip,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: ground,
      border: ground == null
          ? Border.all(color: AppColors.control, width: 1.5)
          : null,
    ),
    child: Icon(icon, size: AppSize.icon, color: color),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.icon, this.bad = false, this.strong = false});

  final String text;
  final IconData? icon;
  final bool bad;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon != null) ...[
        Icon(
          icon,
          size: AppSpace.item,
          color: bad ? AppColors.bad : AppColors.good,
          semanticLabel: 'Works',
        ),
        const SizedBox(width: AppSpace.hair),
      ],
      Flexible(
        child: Text(
          text,
          style: AppText.label.copyWith(
            color: bad
                ? AppColors.bad
                : strong
                ? AppColors.text
                : null,
          ),
        ),
      ),
    ],
  );
}
