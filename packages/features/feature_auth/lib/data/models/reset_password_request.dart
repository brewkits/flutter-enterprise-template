class ResetPasswordRequest {
  ResetPasswordRequest({
    required this.confirmationCode,
    required this.email,
    required this.newPassword,
  });
  final String confirmationCode;
  final String email;
  final String newPassword;

  Map<String, dynamic> toJson() => {
    'confirmation_code': confirmationCode,
    'email': email,
    'password': newPassword,
  };
}
