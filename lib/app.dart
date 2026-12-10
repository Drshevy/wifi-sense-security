import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:provider/provider.dart';

import 'screens/alert_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/wifi_service.dart';
import 'state/auth_controller.dart';
import 'state/security_controller.dart';
import 'state/settings_controller.dart';
import 'theme.dart';

class WifiSenseApp extends StatelessWidget {
  const WifiSenseApp({
    super.key,
    required this.settings,
    required this.auth,
    required this.security,
    required this.wifi,
  });

  final SettingsController settings;
  final AuthController auth;
  final SecurityController security;
  final WifiService wifi;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<SecurityController>.value(value: security),
        Provider<WifiService>.value(value: wifi),
      ],
      child: Consumer<SettingsController>(
        builder: (context, s, _) => MaterialApp(
          title: 'חיישן בית - אבטחה בחישת Wi-Fi',
          debugShowCheckedModeBanner: false,
          locale: const Locale('he', 'IL'),
          supportedLocales: const [Locale('he', 'IL')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: s.themeMode,
          // The full-screen alert sits above every screen, including login.
          builder: (context, child) => Stack(
            children: [
              child ?? const SizedBox.shrink(),
              Consumer<SecurityController>(
                builder: (context, sec, _) => sec.alertActive
                    ? const AlertScreen()
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          home: Consumer<AuthController>(
            builder: (context, a, _) =>
                a.isLoggedIn ? const MainShell() : const LoginScreen(),
          ),
        ),
      ),
    );
  }
}
