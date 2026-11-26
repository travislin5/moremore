class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.signupMethod = 'phone',
    this.firstName,
    this.lastName,
    this.avatarUrl,
    this.phoneNumber,
    this.privacyAcceptedAt,
    this.privacyPolicyVersion,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      role: json['role'] as String? ?? 'user',
      signupMethod: json['signupMethod'] as String? ?? 'phone',
      avatarUrl: json['avatarUrl'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
      privacyAcceptedAt: json['privacyAcceptedAt'] != null
          ? DateTime.tryParse(json['privacyAcceptedAt'] as String)
          : null,
      privacyPolicyVersion: json['privacyPolicyVersion'] as String?,
    );
  }

  final String id;
  final String email;
  final String displayName;
  final String? firstName;
  final String? lastName;
  final String role;
  final String signupMethod;
  final String? avatarUrl;
  final String? phoneNumber;
  final DateTime? privacyAcceptedAt;
  final String? privacyPolicyVersion;

  bool get isVendorAdmin => role == 'vendor_admin';

  bool get needsProfileCompletion {
    if (isVendorAdmin) return false;
    final missingPhone = phoneNumber == null || phoneNumber!.trim().isEmpty;
    final missingEmail = email.trim().isEmpty;
    final missingName = (firstName == null || firstName!.trim().isEmpty) ||
        (lastName == null || lastName!.trim().isEmpty);
    final missingPrivacy = privacyAcceptedAt == null;
    return missingPhone || missingEmail || missingName || missingPrivacy;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'firstName': firstName,
        'lastName': lastName,
        'role': role,
        'signupMethod': signupMethod,
        'avatarUrl': avatarUrl,
        'phoneNumber': phoneNumber,
        if (privacyAcceptedAt != null)
          'privacyAcceptedAt': privacyAcceptedAt!.toIso8601String(),
        if (privacyPolicyVersion != null)
          'privacyPolicyVersion': privacyPolicyVersion,
      };
}
