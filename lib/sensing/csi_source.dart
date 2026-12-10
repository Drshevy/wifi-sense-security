import 'csi_frame.dart';

/// Abstract source of CSI frames.
///
/// The rest of the app (MotionDetector, SecurityController, UI) only depends
/// on this interface, so the mock can be swapped for real hardware without
/// touching anything else.
abstract class CsiSource {
  /// Broadcast stream of CSI frames. Emits nothing before [start] is called.
  Stream<CsiFrame> get frames;

  /// Human readable name, shown in the UI.
  String get label;

  /// Starts producing frames. Safe to call more than once.
  Future<void> start();

  /// Stops producing frames and releases resources. Safe to call more than once.
  Future<void> stop();
}
