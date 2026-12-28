class VerifyConfirmationCodeRequest {
  VerifyConfirmationCodeRequest({
    required this.email,
    required this.confirmationCode,
  });
  final String email;
  final String confirmationCode;

  Map<String, dynamic> toJson() => {
    'email': email,
    'confirmation_code': confirmationCode,
  };
}
