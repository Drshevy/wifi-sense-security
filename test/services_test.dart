import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wifi_sense_security/services/alarm_service.dart';
import 'package:wifi_sense_security/services/auth_service.dart';
import 'package:wifi_sense_security/services/contact_notifier.dart';
import 'package:wifi_sense_security/services/wifi_service.dart';

void main() {
  group('AuthService', () {
    late AuthService auth;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      auth = AuthService(await SharedPreferences.getInstance());
    });

    test('register then login works, wrong password fails', () async {
      expect((await auth.register('A@b.com', 'abcd1234')).success, isTrue);
      expect(auth.currentEmail, 'a@b.com');
      await auth.logout();
      expect(auth.currentEmail, isNull);
      expect((await auth.login('a@b.com', 'abcd1234')).success, isTrue);
      await auth.logout();
      final bad = await auth.login('a@b.com', 'wrong-pass1');
      expect(bad.success, isFalse);
      expect(auth.currentEmail, isNull);
    });

    test('duplicate registration is rejected', () async {
      await auth.register('a@b.com', 'abcd1234');
      final again = await auth.register('A@B.com', 'abcd1234');
      expect(again.success, isFalse);
    });

    test('validation', () {
      expect(AuthService.validateEmail('nope'), isNotNull);
      expect(AuthService.validateEmail('a@b.co'), isNull);
      expect(AuthService.validatePassword('short1'), isNotNull);
      expect(AuthService.validatePassword('onlyletters'), isNotNull);
      expect(AuthService.validatePassword('abcd1234'), isNull);
    });

    test('password is stored hashed, never in clear text', () async {
      await auth.register('a@b.com', 'abcd1234');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('auth_users')!.contains('abcd1234'), isFalse);
    });
  });

  group('ContactLinks', () {
    test('sms uri has number and encoded Hebrew body', () {
      final uri = ContactLinks.sms('050-123 4567', 'שלום עולם');
      expect(uri.scheme, 'sms');
      expect(uri.path, '0501234567');
      expect(uri.queryParameters['body'], 'שלום עולם');
    });

    test('mailto uri has subject and body', () {
      final uri = ContactLinks.email('x@y.com', 'נושא', 'גוף ההודעה');
      expect(uri.scheme, 'mailto');
      expect(uri.path, 'x@y.com');
      expect(uri.queryParameters['subject'], 'נושא');
      expect(uri.queryParameters['body'], 'גוף ההודעה');
    });

    test('message contains name and time', () {
      final m = ContactLinks.message(
        contactName: 'דנה',
        at: DateTime(2026, 12, 10, 9, 5),
      );
      expect(m, contains('דנה'));
      expect(m, contains('09:05'));
    });
  });

  group('WifiService', () {
    test('mock fallback on non-android test host', () async {
      final r = await WifiService().scan();
      expect(r.isMock, isTrue);
      expect(r.networks, isNotEmpty);
    });

    test('password validation only for secured networks', () {
      const secured = WifiNetwork(ssid: 'a', rssi: -40, secured: true);
      const open = WifiNetwork(ssid: 'b', rssi: -40, secured: false);
      expect(WifiService.validatePassword(secured, '123'), isNotNull);
      expect(WifiService.validatePassword(secured, '12345678'), isNull);
      expect(WifiService.validatePassword(open, ''), isNull);
    });

    test('pairing yields progress and completes', () async {
      final msgs = await WifiService()
          .pairWithHub(
            WifiService.mockNetworks.first,
            'password1',
            step: Duration.zero,
          )
          .toList();
      expect(msgs.length, 4);
    });
  });

  test('alarm WAV has a valid header and expected length', () {
    final wav = buildAlarmWav(sampleRate: 8000, seconds: 1);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(wav.length, 44 + 8000 * 2);
  });
}
