/// A single CSI (Channel State Information) measurement.
///
/// [amplitudes] holds one amplitude value per OFDM subcarrier
/// (e.g. 52 for 20 MHz 802.11n, 64 raw on ESP32).
class CsiFrame {
  const CsiFrame({required this.timestamp, required this.amplitudes});

  final DateTime timestamp;
  final List<double> amplitudes;

  int get subcarrierCount => amplitudes.length;
}
