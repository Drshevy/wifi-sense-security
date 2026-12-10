import 'dart:collection';

import 'csi_frame.dart';

/// Result of feeding one frame to the [MotionDetector].
class MotionResult {
  const MotionResult({
    required this.level,
    required this.isMotion,
    required this.windowFull,
  });

  /// Mean temporal variance across subcarriers. Higher = more movement.
  final double level;

  /// True when [level] stayed above the threshold for enough frames.
  final bool isMotion;

  /// False while the sliding window is still filling up (results unreliable).
  final bool windowFull;
}

/// Detects human movement from CSI amplitude fluctuation.
///
/// Idea: in an empty room the amplitude of every subcarrier is almost
/// constant. A moving person changes the multipath, so amplitudes fluctuate.
/// For each subcarrier we compute the variance over a sliding window of the
/// last [windowSize] frames, then average over all subcarriers. If that value
/// exceeds [threshold] for [requiredConsecutive] frames in a row, motion is
/// reported.
class MotionDetector {
  MotionDetector({
    this.windowSize = 30,
    this.threshold = 2.4,
    this.requiredConsecutive = 3,
  }) : assert(windowSize >= 2),
       assert(threshold >= 0),
       assert(requiredConsecutive >= 1);

  final int windowSize;

  /// Variance level above which a frame counts as "movement".
  double threshold;

  /// Debounce: number of consecutive over-threshold frames needed.
  final int requiredConsecutive;

  final Queue<List<double>> _window = Queue<List<double>>();
  int _overCount = 0;

  /// Maps a UI sensitivity (0 = least sensitive, 1 = most) to a threshold.
  static double thresholdForSensitivity(double sensitivity) {
    final s = sensitivity.clamp(0.0, 1.0);
    const least = 6.0;
    const most = 0.8;
    return least + (most - least) * s;
  }

  void reset() {
    _window.clear();
    _overCount = 0;
  }

  MotionResult add(CsiFrame frame) {
    if (_window.isNotEmpty && _window.first.length != frame.amplitudes.length) {
      reset(); // subcarrier count changed (e.g. new source)
    }
    _window.addLast(frame.amplitudes);
    if (_window.length > windowSize) _window.removeFirst();

    final full = _window.length == windowSize;
    final level = _meanVariance();

    if (full && level > threshold) {
      _overCount++;
    } else {
      _overCount = 0;
    }
    return MotionResult(
      level: level,
      isMotion: _overCount >= requiredConsecutive,
      windowFull: full,
    );
  }

  double _meanVariance() {
    if (_window.length < 2) return 0;
    final n = _window.length;
    final width = _window.first.length;
    if (width == 0) return 0;
    var total = 0.0;
    for (var c = 0; c < width; c++) {
      var sum = 0.0;
      for (final row in _window) {
        sum += row[c];
      }
      final mean = sum / n;
      var sq = 0.0;
      for (final row in _window) {
        final d = row[c] - mean;
        sq += d * d;
      }
      total += sq / n;
    }
    return total / width;
  }
}
