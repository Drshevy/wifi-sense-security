import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'csi_frame.dart';
import 'csi_source.dart';

// === REAL HARDWARE PLUGS IN HERE ===
//
// This is the place where real Wi-Fi CSI enters the app.
//
// A phone cannot read CSI from a router. The architecture is therefore:
//
//   [ESP32 / Nexmon router / Intel 5300 hub]  --UDP-->  [this app]
//
// The hub measures CSI and forwards every packet as one UDP datagram to the
// phone's IP address, port [Esp32CsiSource.port] (default 5005).
//
// Expected datagram format = one line of the ESP32-CSI-Tool CSV output:
//
//   CSI_DATA,<role>,<mac>,<rssi>,...,<len>,<first_word>,"[I0 Q0 I1 Q1 ...]"
//
// The last field is a list of signed bytes: imaginary/real pairs, one pair
// per subcarrier. The amplitude of subcarrier k is sqrt(I^2 + Q^2).
// See README.md (section "חיבור חומרה אמיתית") for a hub-side example.
//
// STATUS: written against the documented ESP32-CSI-Tool format and unit
// tested with sample lines, but NOT tested against real hardware.

/// Reads CSI frames from a UDP stream sent by an ESP32 (ESP32-CSI-Tool style).
class Esp32CsiSource implements CsiSource {
  Esp32CsiSource({this.port = 5005, InternetAddress? bindAddress})
    : bindAddress = bindAddress ?? InternetAddress.anyIPv4;

  final int port;
  final InternetAddress bindAddress;

  final StreamController<CsiFrame> _controller =
      StreamController<CsiFrame>.broadcast();
  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _sub;

  @override
  String get label => 'ESP32 (UDP :$port)';

  @override
  Stream<CsiFrame> get frames => _controller.stream;

  @override
  Future<void> start() async {
    if (_socket != null) return;
    final socket = await RawDatagramSocket.bind(bindAddress, port);
    _socket = socket;
    _sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram == null) return;
      final line = utf8.decode(datagram.data, allowMalformed: true);
      final frame = parseCsiLine(line);
      if (frame != null && !_controller.isClosed) _controller.add(frame);
    });
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _socket?.close();
    _socket = null;
  }

  /// Parses one ESP32-CSI-Tool line. Returns null if it is not a CSI line.
  ///
  /// Public and static so it can be unit-tested without a socket.
  static CsiFrame? parseCsiLine(String line, {DateTime? at}) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('CSI_DATA')) return null;
    final open = trimmed.lastIndexOf('[');
    final close = trimmed.lastIndexOf(']');
    if (open < 0 || close <= open) return null;

    final numbers = trimmed
        .substring(open + 1, close)
        .split(RegExp(r'[\s,]+'))
        .where((s) => s.isNotEmpty)
        .map(int.tryParse)
        .toList();
    if (numbers.length < 2 || numbers.contains(null)) return null;

    final amplitudes = <double>[];
    for (var i = 0; i + 1 < numbers.length; i += 2) {
      final a = numbers[i]!.toDouble();
      final b = numbers[i + 1]!.toDouble();
      amplitudes.add(sqrt(a * a + b * b));
    }
    return CsiFrame(timestamp: at ?? DateTime.now(), amplitudes: amplitudes);
  }
}
