import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wifi_sense_security/app.dart';
import 'package:wifi_sense_security/sensing/mock_csi_source.dart';
import 'package:wifi_sense_security/services/auth_service.dart';
import 'package:wifi_sense_security/services/wifi_service.dart';
import 'package:wifi_sense_security/state/auth_controller.dart';
import 'package:wifi_sense_security/state/security_controller.dart';
import 'package:wifi_sense_security/state/settings_controller.dart';

import 'security_controller_test.dart' show FakeAlarm, FakeNotifier;

void main() {
  testWidgets('Hebrew RTL login screen, register, then home screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsController(prefs);
    final auth = AuthController(AuthService(prefs));
    final security = SecurityController(
      settings: settings,
      alarm: FakeAlarm(),
      notifier: FakeNotifier(),
      sourceFactory: (_) => MockCsiSource(autoBursts: false),
    );

    await tester.pumpWidget(
      WifiSenseApp(
        settings: settings,
        auth: auth,
        security: security,
        wifi: WifiService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('התחברות'), findsWidgets);
    final dir = Directionality.of(tester.element(find.text('אימייל')));
    expect(dir, TextDirection.rtl);

    // Switch to registration, fill in and submit.
    await tester.tap(find.text('אין לי חשבון - הרשמה'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'me@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('הרשמה').last);
    // The live sensing stream keeps scheduling frames, so pumpAndSettle
    // would never settle on the home screen. Pump a fixed duration instead.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('מצב המערכת'), findsOneWidget);
    expect(find.text('המערכת מנוטרלת'), findsOneWidget);

    // Dispose explicitly so no timers remain.
    security.dispose();
    await tester.pumpWidget(const SizedBox());
  });
}
