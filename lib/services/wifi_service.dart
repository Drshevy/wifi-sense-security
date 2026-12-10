import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wifi_scan/wifi_scan.dart';

class WifiNetwork {
  const WifiNetwork({
    required this.ssid,
    required this.rssi,
    required this.secured,
  });

  final String ssid;

  /// Signal strength in dBm (e.g. -45 strong, -85 weak).
  final int rssi;
  final bool secured;

  /// 0..4 bars
  int get bars {
    if (rssi >= -55) return 4;
    if (rssi >= -65) return 3;
    if (rssi >= -75) return 2;
    if (rssi >= -85) return 1;
    return 0;
  }
}

class WifiScanResult {
  const WifiScanResult(this.networks, {required this.isMock});
  final List<WifiNetwork> networks;

  /// true when the list is a fake fallback (iOS, no permission, desktop...).
  final bool isMock;
}

/// Lists nearby networks and simulates pairing with a sensing hub.
class WifiService {
  static const mockNetworks = <WifiNetwork>[
    WifiNetwork(ssid: 'Home-WiFi-5G', rssi: -42, secured: true),
    WifiNetwork(ssid: 'Home-WiFi-2.4G', rssi: -51, secured: true),
    WifiNetwork(ssid: 'Cohen_Family', rssi: -68, secured: true),
    WifiNetwork(ssid: 'Guest-Open', rssi: -77, secured: false),
  ];

  /// Scans with wifi_scan (Android only). Falls back to a mocked list on any
  /// other platform or when scanning is not allowed.
  Future<WifiScanResult> scan() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final wifi = WiFiScan.instance;
        final can = await wifi.canStartScan();
        if (can == CanStartScan.yes) {
          await wifi.startScan();
        }
        final canGet = await wifi.canGetScannedResults();
        if (canGet == CanGetScannedResults.yes) {
          final results = await wifi.getScannedResults();
          final bySsid = <String, WifiNetwork>{};
          for (final ap in results) {
            if (ap.ssid.isEmpty) continue;
            final net = WifiNetwork(
              ssid: ap.ssid,
              rssi: ap.level,
              secured: ap.capabilities.contains(RegExp(r'WPA|WEP|SAE|PSK')),
            );
            final old = bySsid[ap.ssid];
            if (old == null || old.rssi < net.rssi) bySsid[ap.ssid] = net;
          }
          if (bySsid.isNotEmpty) {
            final list = bySsid.values.toList()
              ..sort((a, b) => b.rssi.compareTo(a.rssi));
            return WifiScanResult(list, isMock: false);
          }
        }
      } catch (_) {
        // fall through to the mock list
      }
    }
    return const WifiScanResult(mockNetworks, isMock: true);
  }

  static String? validatePassword(WifiNetwork network, String password) {
    if (!network.secured) return null;
    if (password.length < 8) return 'סיסמת Wi-Fi חייבת להכיל לפחות 8 תווים';
    return null;
  }

  /// SIMULATED pairing with a sensing hub: yields progress messages.
  ///
  /// REAL HARDWARE: here the app would send the SSID/password to the hub
  /// (e.g. ESP32 SoftAP provisioning or BLE) and wait for it to join the
  /// network and start streaming CSI. The password is never stored by the app.
  Stream<String> pairWithHub(
    WifiNetwork network,
    String password, {
    Duration step = const Duration(milliseconds: 900),
  }) async* {
    yield 'מתחבר לרשת "${network.ssid}"...';
    await Future<void>.delayed(step);
    yield 'מחפש מרכז חישה (Sensing Hub)...';
    await Future<void>.delayed(step);
    yield 'מכייל את הקליטה ומודד רעש בסיס...';
    await Future<void>.delayed(step);
    yield 'הצימוד הושלם (בסימולציה)';
  }
}
