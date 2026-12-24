import 'dart:math' as math;

class Vector3Reading {
  final double x;
  final double y;
  final double z;
  final double magnitude;

  Vector3Reading(this.x, this.y, this.z)
    : magnitude = math.sqrt(x * x + y * y + z * z);
}
