import 'package:shared_preferences/shared_preferences.dart';

class Prefs {
  static final Prefs _instance = Prefs._internal();
  factory Prefs() => _instance;
  Prefs._internal();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// X, Y and Z in µT. Null before the first calibration.
  List<double>? get compassOffsets {
    final saved = [
      for (final value in _prefs?.getStringList('compass_offsets') ?? const [])
        ?double.tryParse(value),
    ];
    return saved.length == 3 ? saved : null;
  }

  void saveCompassOffsets(List<double> offsets) => _prefs?.setStringList(
    'compass_offsets',
    [for (final offset in offsets) '$offset'],
  );

  bool get strobeWarningSeen => _prefs?.getBool('strobe_warning_seen') ?? false;
  set strobeWarningSeen(bool value) =>
      _prefs?.setBool('strobe_warning_seen', value);
}
