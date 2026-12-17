import 'dart:math' as math;

int _idCounter = 100;

String uid(String prefix) {
  _idCounter += 1;
  return '${prefix}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${_idCounter.toRadixString(36)}';
}

double clampDouble(double value, double min, double max) =>
    math.min(max, math.max(min, value));
