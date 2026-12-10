import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._service);

  final AuthService _service;

  String? get email => _service.currentEmail;
  bool get isLoggedIn => email != null;

  Future<AuthResult> login(String email, String password) async {
    final r = await _service.login(email, password);
    notifyListeners();
    return r;
  }

  Future<AuthResult> register(String email, String password) async {
    final r = await _service.register(email, password);
    notifyListeners();
    return r;
  }

  Future<void> logout() async {
    await _service.logout();
    notifyListeners();
  }
}
