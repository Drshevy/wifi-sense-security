import 'dart:async';

import 'package:flutter/foundation.dart';

import '../sensing/csi_frame.dart';
import '../sensing/csi_source.dart';
import '../sensing/esp32_csi_source.dart';
import '../sensing/mock_csi_source.dart';
import '../sensing/motion_detector.dart';
import '../services/alarm_service.dart';
import '../services/notification_service.dart';
import 'settings_controller.dart';

typedef CsiSourceFactory = CsiSource Function(SettingsController settings);

/// Default: mock source in simulation mode, UDP/ESP32 source otherwise.
CsiSource defaultCsiSourceFactory(SettingsController s) =>
    s.simulationEnabled ? MockCsiSource() : Esp32CsiSource(port: s.hubPort);

/// Glues together CSI source -> MotionDetector -> alarm / notification / UI.
class SecurityController extends ChangeNotifier {
  SecurityController({
    required SettingsController settings,
    required this._alarm,
    required this._notifier,
    this._sourceFactory = defaultCsiSourceFactory,
    this.exitDelay = const Duration(seconds: 5),
    this.historyLength = 80,
  }) : _settings = settings,
       _detector = MotionDetector(
         threshold: MotionDetector.thresholdForSensitivity(
           settings.sensitivity,
         ),
       ) {
    _lastSimulation = settings.simulationEnabled;
    _settings.addListener(_onSettingsChanged);
  }

  final SettingsController _settings;
  final AlarmPlayer _alarm;
  final AlertNotifier _notifier;
  final CsiSourceFactory _sourceFactory;
  final MotionDetector _detector;

  /// Grace period after arming so the user can leave the room.
  final Duration exitDelay;
  final int historyLength;

  CsiSource? _source;
  StreamSubscription<CsiFrame>? _sub;
  late bool _lastSimulation;
  int _frameCounter = 0;
  DateTime? _armedAt;

  bool _armed = false;
  bool _alertActive = false;
  String? _sourceError;
  double _motionLevel = 0;
  bool _motionNow = false;
  DateTime? _lastAlertAt;
  final List<double> _history = <double>[];

  bool get armed => _armed;
  bool get alertActive => _alertActive;
  double get motionLevel => _motionLevel;
  bool get motionNow => _motionNow;
  double get threshold => _detector.threshold;
  List<double> get history => List.unmodifiable(_history);
  DateTime? get lastAlertAt => _lastAlertAt;
  String? get sourceError => _sourceError;
  String get sourceLabel => _source?.label ?? '—';
  bool get isSimulation => _source is MockCsiSource;

  /// True while the exit delay after arming is still running.
  bool get inExitDelay =>
      _armed &&
      _armedAt != null &&
      DateTime.now().difference(_armedAt!) < exitDelay;

  Future<void> start() async {
    await _notifier.init();
    await _startSource();
  }

  Future<void> _startSource() async {
    await _sub?.cancel();
    await _source?.stop();
    _detector.reset();
    _sourceError = null;
    final source = _sourceFactory(_settings);
    _source = source;
    _sub = source.frames.listen(_onFrame);
    try {
      await source.start();
    } catch (e) {
      _sourceError = 'לא ניתן להתחיל לקבל נתוני חישה: $e';
    }
    notifyListeners();
  }

  void _onSettingsChanged() {
    _detector.threshold = MotionDetector.thresholdForSensitivity(
      _settings.sensitivity,
    );
    if (_settings.simulationEnabled != _lastSimulation) {
      _lastSimulation = _settings.simulationEnabled;
      unawaited(_startSource());
    }
    notifyListeners();
  }

  void _onFrame(CsiFrame frame) {
    final result = _detector.add(frame);
    _motionLevel = result.level;
    _motionNow = result.isMotion;
    _history.add(result.level);
    if (_history.length > historyLength) _history.removeAt(0);

    if (_armed && !_alertActive && result.isMotion && !inExitDelay) {
      unawaited(_triggerAlert());
    }
    _frameCounter++;
    if (_frameCounter % 2 == 0 || _alertActive) notifyListeners();
  }

  Future<void> _triggerAlert() async {
    _alertActive = true;
    _lastAlertAt = DateTime.now();
    notifyListeners();
    await _alarm.start();
    await _notifier.showMotionAlert();
  }

  void arm() {
    if (_armed) return;
    _armed = true;
    _armedAt = DateTime.now();
    _detector.reset();
    notifyListeners();
  }

  Future<void> disarm() async {
    _armed = false;
    _armedAt = null;
    if (_alertActive) {
      _alertActive = false;
      await _alarm.stop();
    }
    notifyListeners();
  }

  /// Dismisses the alert. With [disarmSystem] the system is also disarmed,
  /// otherwise it stays armed (with a fresh exit delay).
  Future<void> dismissAlert({required bool disarmSystem}) async {
    if (disarmSystem) {
      await disarm();
      return;
    }
    _alertActive = false;
    _armedAt = DateTime.now();
    _detector.reset();
    await _alarm.stop();
    notifyListeners();
  }

  /// Demo helper: forces a movement burst when the mock source is active.
  void simulateMovement() {
    final s = _source;
    if (s is MockCsiSource) s.triggerMovement();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _sub?.cancel();
    _source?.stop();
    _alarm.stop();
    super.dispose();
  }
}
