import '../models/app_user.dart';

class AuthService {
  static const Map<String, Map<String, String>> _users = {
    'alm': {'password': '123', 'displayName': 'علم', 'role': 'مدير النظام'},
  };

  static AppUser? login(String username, String password) {
    final cleanUsername = username.trim();
    final user = _users[cleanUsername];
    if (user == null) return null;
    if (user['password'] != password) return null;

    return AppUser(
      username: cleanUsername,
      displayName: user['displayName']!,
      role: user['role']!,
    );
  }
}
