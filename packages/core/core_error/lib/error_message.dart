import 'package:core_domain/constants/enum/api_code.dart';
import 'package:equatable/equatable.dart';

class ErrorMessage extends Equatable {
  const ErrorMessage({
    required this.message,
    this.apiCode,
    this.uiType = ErrorUiType.toast,
  });

  final String message;
  final ApiCode? apiCode;
  final ErrorUiType uiType;

  @override
  List<Object?> get props => [message, apiCode, uiType];
}

enum ErrorUiType { toast, dialog }
