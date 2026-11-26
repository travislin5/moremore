import 'package:senior_course_backend/db/database.dart';

class User {
  const User({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.signupMethod = 'phone',
    this.firstName,
    this.lastName,
    this.googleId,
    this.lineId,
    this.avatarUrl,
    this.phoneNumber,
    this.privacyAcceptedAt,
    this.privacyPolicyVersion,
    this.createdAt,
  });

  factory User.fromRow(Map<String, String?> row) {
    return User(
      id: row['id'] ?? '',
      googleId: row['google_id'],
      lineId: row['line_id'],
      email: row['email'] ?? '',
      displayName: row['display_name'] ?? '',
      firstName: row['first_name'],
      lastName: row['last_name'],
      avatarUrl: row['avatar_url'],
      phoneNumber: row['phone_number'],
      role: row['role'] ?? 'user',
      signupMethod: row['signup_method'] ?? 'phone',
      privacyAcceptedAt: row['privacy_accepted_at'] != null
          ? parseUtcDateTime(row['privacy_accepted_at']!)
          : null,
      privacyPolicyVersion: row['privacy_policy_version'],
      createdAt:
          row['created_at'] != null ? parseUtcDateTime(row['created_at']!) : null,
    );
  }

  final String id;
  final String? googleId;
  final String? lineId;
  final String email;
  final String displayName;
  final String? firstName;
  final String? lastName;
  final String? avatarUrl;
  final String? phoneNumber;
  final String role;
  final String signupMethod;
  final DateTime? privacyAcceptedAt;
  final String? privacyPolicyVersion;
  final DateTime? createdAt;

  bool get isVendorAdmin => role == 'vendor_admin';

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'firstName': firstName,
        'lastName': lastName,
        'avatarUrl': avatarUrl,
        'phoneNumber': phoneNumber,
        'role': role,
        'signupMethod': signupMethod,
        if (privacyAcceptedAt != null)
          'privacyAcceptedAt': privacyAcceptedAt!.toIso8601String(),
        if (privacyPolicyVersion != null)
          'privacyPolicyVersion': privacyPolicyVersion,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };
}
