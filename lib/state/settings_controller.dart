import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User settings persisted in shared_preferences.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    contactName = _prefs.getString('contact_name') ?? '';
    contactPhone = _prefs.getString('contact_phone') ?? '';
    contactEmail = _prefs.getString('contact_email') ?? '';
    sensitivity = _prefs.getDouble('sensitivity') ?? 0.5;
    simulationEnabled = _prefs.getBool('simulation') ?? true;
    hubPort = _prefs.getInt('hub_port') ?? 5005;
    pairedNetwork = _prefs.getString('paired_network');
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == _prefs.getString('theme_mode'),
      orElse: () => ThemeMode.system,
    );
  }

  final SharedPreferences _prefs;

  late String contactName;
  late String contactPhone;
  late String contactEmail;

  /// 0 = least sensitive, 1 = most sensitive.
  late double sensitivity;

  /// true = MockCsiSource, false = real hub (Esp32CsiSource).
  late bool simulationEnabled;

  /// UDP port the hub streams CSI to.
  late int hubPort;

  /// SSID of the network the (simulated) hub was paired with.
  String? pairedNetwork;

  late ThemeMode themeMode;

  bool get hasContact => contactPhone.isNotEmpty || contactEmail.isNotEmpty;

  Future<void> setContact({
    required String name,
    required String phone,
    required String email,
  }) async {
    contactName = name.trim();
    contactPhone = phone.trim();
    contactEmail = email.trim();
    await _prefs.setString('contact_name', contactName);
    await _prefs.setString('contact_phone', contactPhone);
    await _prefs.setString('contact_email', contactEmail);
    notifyListeners();
  }

  Future<void> setSensitivity(double v) async {
    sensitivity = v.clamp(0.0, 1.0);
    await _prefs.setDouble('sensitivity', sensitivity);
    notifyListeners();
  }

  Future<void> setSimulationEnabled(bool v) async {
    simulationEnabled = v;
    await _prefs.setBool('simulation', v);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    await _prefs.setString('theme_mode', m.name);
    notifyListeners();
  }

  Future<void> setPairedNetwork(String? ssid) async {
    pairedNetwork = ssid;
    if (ssid == null) {
      await _prefs.remove('paired_network');
    } else {
      await _prefs.setString('paired_network', ssid);
    }
    notifyListeners();
  }
}
