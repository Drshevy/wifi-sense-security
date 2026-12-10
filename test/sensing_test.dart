import 'package:flutter_test/flutter_test.dart';
import 'package:wifi_sense_security/sensing/csi_frame.dart';
import 'package:wifi_sense_security/sensing/esp32_csi_source.dart';
import 'package:wifi_sense_security/sensing/mock_csi_source.dart';
import 'package:wifi_sense_security/sensing/motion_detector.dart';

CsiFrame constantFrame(double v, {int n = 8}) =>
    CsiFrame(timestamp: DateTime(2026), amplitudes: List<double>.filled(n, v));

void main() {
  group('MotionDetector', () {
    test('constant signal gives zero level and no motion', () {
      final d = MotionDetector(windowSize: 10, threshold: 1);
      late MotionResult r;
      for (var i = 0; i < 20; i++) {
        r = d.add(constantFrame(30));
      }
      expect(r.level, closeTo(0, 1e-9));
      expect(r.isMotion, isFalse);
      expect(r.windowFull, isTrue);
    });

    test('window is not full before windowSize frames', () {
      final d = MotionDetector(windowSize: 10);
      final r = d.add(constantFrame(30));
      expect(r.windowFull, isFalse);
      expect(r.isMotion, isFalse);
    });

    test('computes the exact variance of an alternating signal', () {
      // Values alternate 0,2 -> mean 1, variance 1 for every subcarrier.
      final d = MotionDetector(windowSize: 4, threshold: 100);
      late MotionResult r;
      for (final v in [0.0, 2.0, 0.0, 2.0]) {
        r = d.add(constantFrame(v));
      }
      expect(r.level, closeTo(1.0, 1e-9));
    });

    test('detects motion above threshold only after debounce', () {
      final d = MotionDetector(
        windowSize: 4,
        threshold: 0.5,
        requiredConsecutive: 3,
      );
      final results = <MotionResult>[];
      for (var i = 0; i < 12; i++) {
        results.add(d.add(constantFrame(i.isEven ? 0 : 10)));
      }
      expect(results[3].isMotion, isFalse); // first full window, count=1
      expect(results.last.isMotion, isTrue);
    });

    test('motion clears when signal calms down', () {
      final d = MotionDetector(
        windowSize: 4,
        threshold: 0.5,
        requiredConsecutive: 1,
      );
      for (var i = 0; i < 8; i++) {
        d.add(constantFrame(i.isEven ? 0 : 10));
      }
      late MotionResult r;
      for (var i = 0; i < 8; i++) {
        r = d.add(constantFrame(5));
      }
      expect(r.isMotion, isFalse);
    });

    test('reset clears the window', () {
      final d = MotionDetector(windowSize: 3);
      for (var i = 0; i < 5; i++) {
        d.add(constantFrame(1));
      }
      d.reset();
      expect(d.add(constantFrame(1)).windowFull, isFalse);
    });

    test('sensitivity maps monotonically to threshold', () {
      final low = MotionDetector.thresholdForSensitivity(0);
      final mid = MotionDetector.thresholdForSensitivity(0.5);
      final high = MotionDetector.thresholdForSensitivity(1);
      expect(low, greaterThan(mid));
      expect(mid, greaterThan(high));
      expect(MotionDetector.thresholdForSensitivity(5), high); // clamped
    });
  });

  group('MockCsiSource', () {
    test('frames have the requested number of subcarriers, all >= 0', () {
      final s = MockCsiSource(seed: 1, subcarriers: 52, autoBursts: false);
      final f = s.nextFrame();
      expect(f.subcarrierCount, 52);
      expect(f.amplitudes.every((a) => a >= 0), isTrue);
    });

    test('same seed gives identical output', () {
      final a = MockCsiSource(seed: 7, autoBursts: false);
      final b = MockCsiSource(seed: 7, autoBursts: false);
      for (var i = 0; i < 5; i++) {
        expect(a.nextFrame().amplitudes, b.nextFrame().amplitudes);
      }
    });

    test('idle signal stays below default detection threshold', () {
      final s = MockCsiSource(seed: 3, autoBursts: false);
      final d = MotionDetector(
        threshold: MotionDetector.thresholdForSensitivity(0.5),
      );
      var anyMotion = false;
      double maxLevel = 0;
      for (var i = 0; i < 400; i++) {
        final r = d.add(s.nextFrame());
        anyMotion |= r.isMotion;
        if (r.windowFull && r.level > maxLevel) maxLevel = r.level;
      }
      expect(anyMotion, isFalse);
      expect(maxLevel, lessThan(1.5));
    });

    test('triggered movement raises variance and is detected', () {
      final s = MockCsiSource(seed: 3, autoBursts: false);
      final d = MotionDetector(
        threshold: MotionDetector.thresholdForSensitivity(0.5),
      );
      for (var i = 0; i < 60; i++) {
        d.add(s.nextFrame());
      }
      s.triggerMovement(duration: const Duration(seconds: 4));
      expect(s.isMovementActive, isTrue);
      var detected = false;
      double maxLevel = 0;
      for (var i = 0; i < 80; i++) {
        final r = d.add(s.nextFrame());
        detected |= r.isMotion;
        if (r.level > maxLevel) maxLevel = r.level;
      }
      expect(detected, isTrue);
      expect(maxLevel, greaterThan(2.4));
    });

    test('movement burst ends by itself', () {
      final s = MockCsiSource(seed: 5, autoBursts: false);
      s.triggerMovement(duration: const Duration(seconds: 1));
      for (var i = 0; i < 30; i++) {
        s.nextFrame();
      }
      expect(s.isMovementActive, isFalse);
    });

    test('stream emits frames after start and stops after stop', () async {
      final s = MockCsiSource(
        seed: 2,
        frameInterval: const Duration(milliseconds: 1),
        autoBursts: false,
      );
      final future = s.frames.take(3).toList();
      await s.start();
      final frames = await future.timeout(const Duration(seconds: 5));
      await s.stop();
      expect(frames, hasLength(3));
    });
  });

  group('Esp32CsiSource.parseCsiLine', () {
    test('parses I/Q pairs to amplitudes', () {
      const line =
          'CSI_DATA,AP,aa:bb:cc:dd:ee:ff,-50,11,1,0,1,1,1,0,0,0,0,-92,0,6,2,123456,0,128,0,8,0,"[3 4 0 5 -6 -8 0 0]"';
      final f = Esp32CsiSource.parseCsiLine(line)!;
      expect(f.amplitudes, [5.0, 5.0, 10.0, 0.0]);
    });

    test('accepts comma separated arrays', () {
      final f = Esp32CsiSource.parseCsiLine('CSI_DATA,x,"[3,4]"')!;
      expect(f.amplitudes, [5.0]);
    });

    test('returns null for non-CSI or malformed lines', () {
      expect(Esp32CsiSource.parseCsiLine('hello'), isNull);
      expect(Esp32CsiSource.parseCsiLine('CSI_DATA,no array'), isNull);
      expect(Esp32CsiSource.parseCsiLine('CSI_DATA,"[1 x]"'), isNull);
    });
  });
}
