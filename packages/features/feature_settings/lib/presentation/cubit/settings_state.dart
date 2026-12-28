import 'package:equatable/equatable.dart';

class SettingsData extends Equatable {
  const SettingsData({
    this.isDeletingAccount = false,
    this.isLoggingOut = false,
    this.showBiometricLogin = false,
    this.isBiometricLoginOn = false,
    this.isChangingBiometricLogin = false,
  });

  /// True while the account deletion request is in flight.
  final bool isDeletingAccount;
  final bool isLoggingOut;

  /// Whether the biometric login switch is shown.
  final bool showBiometricLogin;
  final bool isBiometricLoginOn;

  /// True while it is being turned on or off.
  final bool isChangingBiometricLogin;

  SettingsData copyWith({
    bool? isDeletingAccount,
    bool? isLoggingOut,
    bool? showBiometricLogin,
    bool? isBiometricLoginOn,
    bool? isChangingBiometricLogin,
  }) {
    return SettingsData(
      isDeletingAccount: isDeletingAccount ?? this.isDeletingAccount,
      isLoggingOut: isLoggingOut ?? this.isLoggingOut,
      showBiometricLogin: showBiometricLogin ?? this.showBiometricLogin,
      isBiometricLoginOn: isBiometricLoginOn ?? this.isBiometricLoginOn,
      isChangingBiometricLogin: isChangingBiometricLogin ?? this.isChangingBiometricLogin,
    );
  }

  @override
  List<Object?> get props => [
    isDeletingAccount,
    isLoggingOut,
    showBiometricLogin,
    isBiometricLoginOn,
    isChangingBiometricLogin,
  ];
}
