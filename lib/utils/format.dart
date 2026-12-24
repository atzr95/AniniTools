/// Uses a real minus sign and never gives "−0.0".
String formatNumber(double value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  if (!text.startsWith('-')) return text;
  final size = text.substring(1);
  return double.parse(size) == 0 ? size : '−$size';
}

/// "66.0 m", or a dash when the height is not known.
String formatHeight(double? meters) =>
    meters == null ? '–' : '${formatNumber(meters)} m';

/// "6 m" or "2.0 km".
String formatDistance(double meters) =>
    meters < 1000 ? '${meters.ceil()} m' : '${formatNumber(meters / 1000)} km';

/// "3.139040, 101.686920": a form that map apps understand.
String formatForMaps(double latitude, double longitude) =>
    '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

String formatLatitude(double value, [int digits = 4]) =>
    '${value.abs().toStringAsFixed(digits)}° ${value < 0 ? 'S' : 'N'}';

String formatLongitude(double value, [int digits = 4]) =>
    '${value.abs().toStringAsFixed(digits)}° ${value < 0 ? 'W' : 'E'}';
