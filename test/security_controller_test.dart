import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wifi_sense_security/sensing/csi_frame.dart';
import 'package:wifi_sense_security/sensing/csi_source.dart';
import 'package:wifi_sense_security/sensing/mock_csi_source.dart';
import 'package:wifi_sense_security/services/alarm_service.dart';
import 'package:wifi_sense_security/services/notification_service.dart';
import 'package:wifi_sense_security/state/security_controller.dart';
import 'package:wifi_sense_security/state/settings_controller.dart';

class FakeAlarm implements AlarmPlayer {
  int starts = 0;
  int stops = 0;
  @override
  Future<void> start() async => starts++;
  @override
  Future<void> stop() async => stops++;
}

class FakeNotifier implements AlertNotifier {
  int shown = 0;
  @override
  Future<void> init() async {}
  @override
  Future<void> showMotionAlert() async => shown++;
}

/// A source driven manually: frames come from a MockCsiSource generator,
/// but are pushed synchronously by the test (no real-time waiting).
class ManualSource implements CsiSource {
  ManualSource(this.generator);

  final MockCsiSource generator;
  final StreamController<CsiFrame> _c = StreamController<CsiFrame>.broadcast();

  @override
  String get label => 'manual';
  @override
  Stream<CsiFrame> get frames => _c.stream;
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async {}

  Future<void> pump(int n) async {
    for (var i = 0; i < n; i++) {
      _c.add(generator.nextFrame());
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  late MockCsiSource mock;
  late ManualSource source;
  late FakeAlarm alarm;
  late FakeNotifier notifier;
  late SecurityController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsController(await SharedPreferences.getInstance());
    mock = MockCsiSource(seed: 11, autoBursts: false);
    source = ManualSource(mock);
    alarm = FakeAlarm();
    notifier = FakeNotifier();
    controller = SecurityController(
      settings: settings,
      alarm: alarm,
      notifier: notifier,
      sourceFactory: (_) => source,
      exitDelay: Duration.zero,
    );
    await controller.start();
    await source.pump(60); // fill the window with quiet frames
  });

  tearDown(() => controller.dispose());

  test('quiet signal never alerts, even when armed', () async {
    controller.arm();
    await source.pump(200);
    expect(controller.alertActive, isFalse);
    expect(alarm.starts, 0);
  });

  test('no alert while disarmed even with movement', () async {
    mock.triggerMovement();
    await source.pump(100);
    expect(controller.alertActive, isFalse);
    expect(alarm.starts, 0);
  });

  test('armed + movement triggers alarm and notification once', () async {
    controller.arm();
    mock.triggerMovement();
    await source.pump(100);
    expect(controller.alertActive, isTrue);
    expect(alarm.starts, 1);
    expect(notifier.shown, 1);
  });

  test('dismissing with disarm stops the alarm and disarms', () async {
    controller.arm();
    mock.triggerMovement();
    await source.pump(100);
    expect(controller.alertActive, isTrue);
    await controller.dismissAlert(disarmSystem: true);
    expect(controller.alertActive, isFalse);
    expect(controller.armed, isFalse);
    expect(alarm.stops, greaterThan(0));
  });

  test('silence keeps the system armed', () async {
    controller.arm();
    mock.triggerMovement();
    await source.pump(100);
    await controller.dismissAlert(disarmSystem: false);
    expect(controller.alertActive, isFalse);
    expect(controller.armed, isTrue);
  });

  test('exit delay suppresses alerts right after arming', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsController(await SharedPreferences.getInstance());
    final gen = MockCsiSource(seed: 4, autoBursts: false);
    final src = ManualSource(gen);
    final c = SecurityController(
      settings: settings,
      alarm: FakeAlarm(),
      notifier: FakeNotifier(),
      sourceFactory: (_) => src,
      exitDelay: const Duration(minutes: 5),
    );
    await c.start();
    await src.pump(60);
    c.arm();
    expect(c.inExitDelay, isTrue);
    gen.triggerMovement();
    await src.pump(100);
    expect(c.alertActive, isFalse);
    c.dispose();
  });
}
