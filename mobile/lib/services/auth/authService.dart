// Login, session restore and logout against /api/v1/auth
import '../../models/userModel.dart';
import '../api/apiClient.dart';
import 'tokenStore.dart';

class AuthService {
  AuthService(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  Future<SessionUser> login(String email, String password) async {
    final body = await _api.post('/api/v1/auth/login', {'email': email, 'password': password});
    final user = SessionUser.fromJson(body['user'] as Map<String, dynamic>);
    await _tokens.save(body['token'] as String, user);
    return user;
  }

  Future<SessionUser?> restore() => _tokens.readUser();

  Future<void> logout() => _tokens.clear();
}
