import 'dart:async';
import 'dart:math';

import 'csi_frame.dart';
import 'csi_source.dart';

/// Generates synthetic CSI frames so the app runs without any hardware.
///
/// * Idle: every subcarrier has a stable baseline amplitude plus Gaussian
///   noise and a very slow drift.
/// * Movement: from time to time a random "human movement" burst of a few
///   seconds adds a slow sinusoidal fluctuation (0.5-2 Hz, like a walking
///   person) with a different phase on every subcarrier.
class MockCsiSource implements CsiSource {
  MockCsiSource({
    int? seed,
    this.subcarriers = 52,
    this.frameInterval = const Duration(milliseconds: 50),
    this.noiseSigma = 0.6,
    this.burstAmplitude = 4.5,
    this.burstProbabilityPerSecond = 0.04,
    this.autoBursts = true,
  }) : _random = Random(seed) {
    _baseline = List<double>.generate(
      subcarriers,
      (i) => 30 + 8 * sin(i / subcarriers * 2 * pi) + _random.nextDouble() * 2,
    );
    _phases = List<double>.generate(
      subcarriers,
      (_) => _random.nextDouble() * 2 * pi,
    );
  }

  final Random _random;
  final int subcarriers;
  final Duration frameInterval;
  final double noiseSigma;
  final double burstAmplitude;

  /// Chance per second that a random movement burst starts.
  final double burstProbabilityPerSecond;

  /// When false, movement only happens when [triggerMovement] is called.
  final bool autoBursts;

  late final List<double> _baseline;
  late final List<double> _phases;
  final StreamController<CsiFrame> _controller =
      StreamController<CsiFrame>.broadcast();
  Timer? _timer;

  int _frameIndex = 0;
  int _burstFramesLeft = 0;
  int _burstTotalFrames = 0;
  double _burstFrequencyHz = 1;
  double _drift = 0;

  @override
  String get label => 'סימולציה (MockCsiSource)';

  @override
  Stream<CsiFrame> get frames => _controller.stream;

  /// True while a movement burst is in progress.
  bool get isMovementActive => _burstFramesLeft > 0;

  /// Forces a movement burst (used by the "simulate movement" button and tests).
  void triggerMovement({Duration duration = const Duration(seconds: 4)}) {
    _burstTotalFrames = max(
      1,
      duration.inMicroseconds ~/ frameInterval.inMicroseconds,
    );
    _burstFramesLeft = _burstTotalFrames;
    _burstFrequencyHz = 0.5 + _random.nextDouble() * 1.5;
  }

  /// Produces the next frame synchronously. Public so tests can drive the
  /// generator deterministically without timers.
  CsiFrame nextFrame({DateTime? at}) {
    final dt = frameInterval.inMicroseconds / 1e6;
    final t = _frameIndex * dt;
    _frameIndex++;

    if (autoBursts &&
        _burstFramesLeft == 0 &&
        _random.nextDouble() < burstProbabilityPerSecond * dt) {
      triggerMovement(duration: Duration(seconds: 2 + _random.nextInt(4)));
    }

    // Slow random-walk drift shared by all subcarriers (temperature, AGC).
    _drift = (_drift * 0.999) + _gauss() * 0.01;

    // Smooth fade in/out envelope so bursts do not start abruptly.
    var envelope = 0.0;
    if (_burstFramesLeft > 0) {
      final progress = 1 - _burstFramesLeft / _burstTotalFrames;
      envelope = sin(progress * pi).clamp(0.0, 1.0);
      envelope = min(1.0, envelope * 2.5);
      _burstFramesLeft--;
    }

    final amps = List<double>.generate(subcarriers, (i) {
      final noise = _gauss() * noiseSigma;
      final movement =
          envelope *
          burstAmplitude *
          sin(2 * pi * _burstFrequencyHz * t + _phases[i]);
      final value = _baseline[i] + _drift + noise + movement;
      return value < 0 ? 0.0 : value;
    });

    return CsiFrame(timestamp: at ?? DateTime.now(), amplitudes: amps);
  }

  @override
  Future<void> start() async {
    if (_timer != null) return;
    _timer = Timer.periodic(frameInterval, (_) {
      if (!_controller.isClosed) _controller.add(nextFrame());
    });
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  /// Box-Muller transform: standard normal sample.
  double _gauss() {
    final u1 = 1 - _random.nextDouble();
    final u2 = _random.nextDouble();
    return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
  }
}
