import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Result of an auth operation. [error] is a Hebrew message for the UI.
class AuthResult {
  const AuthResult.ok() : error = null;
  const AuthResult.fail(this.error);
  final String? error;
  bool get success => error == null;
}

/// LOCAL MOCK AUTHENTICATION - for the prototype only.
///
/// Users live in shared_preferences (on the device), passwords are stored as
/// salted, iterated SHA-256 hashes. This is NOT production security.
///
/// TODO(firebase): replace this class with Firebase Auth:
///   1. add firebase_core + firebase_auth, run "flutterfire configure";
///   2. implement [register] with createUserWithEmailAndPassword,
///      [login] with signInWithEmailAndPassword, [logout] with signOut,
///      and restore the session from FirebaseAuth.instance.currentUser;
///   3. keep the same method signatures so the UI does not change.
class AuthService {
  AuthService(this._prefs);

  static const _usersKey = 'auth_users';
  static const _sessionKey = 'auth_session_email';
  static const _iterations = 2000;

  final SharedPreferences _prefs;

  /// Email of the logged in user, or null.
  String? get currentEmail => _prefs.getString(_sessionKey);

  static String? validateEmail(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'נא להזין אימייל';
    final re = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
    if (!re.hasMatch(v)) return 'כתובת אימייל לא תקינה';
    return null;
  }

  static String? validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'נא להזין סיסמה';
    if (v.length < 8) return 'הסיסמה חייבת להכיל לפחות 8 תווים';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
      return 'הסיסמה חייבת להכיל אותיות ומספרים';
    }
    return null;
  }

  Future<AuthResult> register(String email, String password) async {
    final emailError = validateEmail(email);
    if (emailError != null) return AuthResult.fail(emailError);
    final passError = validatePassword(password);
    if (passError != null) return AuthResult.fail(passError);

    final key = _normalize(email);
    final users = _readUsers();
    if (users.containsKey(key)) {
      return const AuthResult.fail('כבר קיים משתמש עם האימייל הזה');
    }
    final salt = _newSalt();
    users[key] = {'salt': salt, 'hash': hashPassword(password, salt)};
    await _prefs.setString(_usersKey, jsonEncode(users));
    await _prefs.setString(_sessionKey, key);
    return const AuthResult.ok();
  }

  Future<AuthResult> login(String email, String password) async {
    final emailError = validateEmail(email);
    if (emailError != null) return AuthResult.fail(emailError);
    if (password.isEmpty) return const AuthResult.fail('נא להזין סיסמה');

    final key = _normalize(email);
    final user = _readUsers()[key];
    if (user == null ||
        hashPassword(password, user['salt'] as String) != user['hash']) {
      return const AuthResult.fail('אימייל או סיסמה שגויים');
    }
    await _prefs.setString(_sessionKey, key);
    return const AuthResult.ok();
  }

  Future<void> logout() async {
    await _prefs.remove(_sessionKey);
  }

  /// Salted, iterated SHA-256 (hex).
  static String hashPassword(String password, String salt) {
    List<int> bytes = utf8.encode('$salt:$password');
    for (var i = 0; i < _iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return hex(bytes);
  }

  static String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static String _normalize(String email) => email.trim().toLowerCase();

  static String _newSalt() {
    final rnd = Random.secure();
    return hex(List<int>.generate(16, (_) => rnd.nextInt(256)));
  }

  Map<String, Map<String, dynamic>> _readUsers() {
    final raw = _prefs.getString(_usersKey);
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
    );
  }
}
