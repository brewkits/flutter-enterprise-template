class RefreshTokenRequest {
  RefreshTokenRequest({required this.refreshToken, required this.userType});
  final String refreshToken;
  final String userType;

  Map<String, dynamic> toJson() => {
    'refresh_token': refreshToken,
    'user_type': userType,
  };
}
