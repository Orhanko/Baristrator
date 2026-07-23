import 'package:equatable/equatable.dart';

class Manager extends Equatable {
  final String id;
  final String userId;
  final String venueId;
  final String email;
  final String? fullName;
  final String? phone;
  final String role;
  final bool active;
  final DateTime createdAt;

  const Manager({
    required this.id,
    required this.userId,
    required this.venueId,
    required this.email,
    this.fullName,
    this.phone,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  factory Manager.fromJson(Map<String, dynamic> json) {
    return Manager(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      venueId: json['venue_id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String?,
      phone: json['phone'] as String?,
      role: json['role'] as String,
      active: json['active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        venueId,
        email,
        fullName,
        phone,
        role,
        active,
        createdAt,
      ];
}
