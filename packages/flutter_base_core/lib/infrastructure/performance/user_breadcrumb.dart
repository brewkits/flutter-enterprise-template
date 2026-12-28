import 'package:equatable/equatable.dart';

/// Represents a single user action or system event in the RUM trail.
class UserBreadcrumb extends Equatable {
  const UserBreadcrumb({
    required this.category,
    required this.message,
    required this.timestamp,
    this.data,
  });

  final String category;
  final String message;
  final DateTime timestamp;
  final Map<String, dynamic>? data;

  @override
  List<Object?> get props => [category, message, timestamp, data];

  Map<String, dynamic> toJson() => {
    'category': category,
    'message': message,
    'timestamp': timestamp.toIso8601String(),
    if (data != null) 'data': data,
  };
}
