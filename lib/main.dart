import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/alarm_service.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/wifi_service.dart';
import 'state/auth_controller.dart';
import 'state/security_controller.dart';
import 'state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final settings = SettingsController(prefs);
  final auth = AuthController(AuthService(prefs));
  final security = SecurityController(
    settings: settings,
    alarm: AudioAlarmPlayer(),
    notifier: LocalAlertNotifier(),
  );
  await security.start();

  runApp(
    WifiSenseApp(
      settings: settings,
      auth: auth,
      security: security,
      wifi: WifiService(),
    ),
  );
}
