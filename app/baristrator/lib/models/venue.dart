import 'package:equatable/equatable.dart';

class Venue extends Equatable {
  final String id;
  final String name;
  final String? address;
  final String? city;
  final String? country;
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Venue({
    required this.id,
    required this.name,
    this.address,
    this.city,
    this.country,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
  });

  Venue copyWith({
    String? id,
    String? name,
    String? address,
    String? city,
    String? country,
    bool? active,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Venue(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      city: city ?? this.city,
      country: country ?? this.country,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Venue.fromJson(Map<String, dynamic> json) {
    return Venue(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String?,
      city: json['city'] as String?,
      country: json['country'] as String?,
      active: json['active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'address': address,
      'city': city,
      'country': country,
      'active': active,
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        address,
        city,
        country,
        active,
        createdAt,
        updatedAt,
      ];
}
