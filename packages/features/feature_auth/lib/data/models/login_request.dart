class LoginRequest {
  LoginRequest({required this.email, required this.password});
  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
    'email': email,
    'password': password,
  };
}

class RefreshTokenRequest {
  RefreshTokenRequest({required this.refreshToken, required this.userType});
  final String refreshToken;
  final String userType;

  Map<String, dynamic> toJson() => {
    'refresh_token': refreshToken,
    'user_type': userType,
  };
}
