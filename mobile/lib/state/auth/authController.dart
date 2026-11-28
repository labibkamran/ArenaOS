// Session owner: sign-in, restore, sign-out, home data and the tenant brand colour
import 'package:flutter/material.dart';

import '../../models/homeModel.dart';
import '../../models/userModel.dart';
import '../../services/api/apiClient.dart';
import '../../services/auth/authService.dart';
import '../../services/league/leagueService.dart';
import '../../theme/appTheme.dart';
import '../shared/errorText.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._auth, this._leagues, this._api);

  final AuthService _auth;
  final LeagueService _leagues;
  final ApiClient _api;

  String get serverUrl => _api.serverUrl;

  Future<void> updateServerUrl(String value) async {
    await _api.setServerUrl(value);
    notifyListeners();
  }

  SessionUser? user;
  HomeData? home;
  bool isBusy = false;
  bool isRestoring = true;
  String? errorMessage;

  bool get isSignedIn => user != null;
  Color get brandColor => AppColors.parseHex(home?.tenant?.primaryColor);

  Future<void> restore() async {
    user = await _auth.restore();
    if (user != null) await loadHome();
    isRestoring = false;
    notifyListeners();
  }

  String? emailProblem(String email) {
    final value = email.trim();
    if (value.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) return 'Enter a full email, like name@arenaos.test.';
    return null;
  }

  String? passwordProblem(String password) => password.isEmpty ? 'Enter your password.' : null;

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  Future<bool> signIn(String email, String password) async {
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      user = await _auth.login(email.trim(), password);
      await loadHome();
      return true;
    } catch (error) {
      errorMessage = describeError(error);
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> loadHome() async {
    try {
      home = (await _leagues.fetchHome()).value;
    } on ApiException catch (error) {
      if (error.code == 'UNAUTHENTICATED') await signOut();
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    await _auth.logout();
    user = null;
    home = null;
    notifyListeners();
  }
}
